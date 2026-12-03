#include "BookmarkManager.hpp"
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>

BookmarkManager::BookmarkManager(QObject *parent) : QObject(parent) { load(); }

QVariantList BookmarkManager::bookmarks() const { return m_bookmarks; }

QString BookmarkManager::getConfigPath() const {
  QString configDir =
      QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) +
      "/ciel/files";
  QDir().mkpath(configDir); // Create directory if it doesn't exist
  return configDir + "/bookmarks.json";
}

void BookmarkManager::load() {
  QFile file(getConfigPath());
  if (!file.open(QIODevice::ReadOnly)) {
    return;
  }

  QByteArray data = file.readAll();
  QJsonDocument doc = QJsonDocument::fromJson(data);
  if (doc.isArray()) {
    m_bookmarks = doc.array().toVariantList();
    emit bookmarksChanged();
  }
}

void BookmarkManager::save() {
  QFile file(getConfigPath());
  if (file.open(QIODevice::WriteOnly)) {
    QJsonArray array = QJsonArray::fromVariantList(m_bookmarks);
    QJsonDocument doc(array);
    file.write(doc.toJson());
    file.close();
  }
}

void BookmarkManager::addBookmark(const QString &name, const QString &path,
                                  const QString &icon) {
  QString finalPath = path;
  while (finalPath.endsWith('/') && finalPath.length() > 1)
    finalPath.chop(1);

  QString finalName = name.trimmed();
  if (finalName.isEmpty())
    finalName = "Folder";

  for (const QVariant &item : m_bookmarks) {
    if (item.toMap()["path"].toString() == finalPath) {
      return;
    }
  }

  bool nameExists = true;
  int counter = 2;
  QString baseName = finalName;

  while (nameExists) {
    nameExists = false;
    for (const QVariant &item : m_bookmarks) {
      if (item.toMap()["name"].toString() == finalName) {
        nameExists = true;
        finalName = baseName + " (" + QString::number(counter) + ")";
        counter++;
        break;
      }
    }
  }

  QVariantMap newBookmark;
  newBookmark["name"] = finalName;
  newBookmark["path"] = finalPath;
  newBookmark["icon"] = icon;

  m_bookmarks.append(newBookmark);
  save();
  emit bookmarksChanged();
}

void BookmarkManager::removeBookmark(const QString &path) {
  for (int i = 0; i < m_bookmarks.size(); ++i) {
    if (m_bookmarks[i].toMap()["path"].toString() == path) {
      m_bookmarks.removeAt(i);
      save();
      emit bookmarksChanged();
      break;
    }
  }
}
