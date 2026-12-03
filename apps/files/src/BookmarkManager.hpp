#pragma once

#include <QList>
#include <QObject>
#include <QString>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

class BookmarkManager : public QObject {
  Q_OBJECT
  QML_ELEMENT
  QML_SINGLETON
  Q_PROPERTY(QVariantList bookmarks READ bookmarks NOTIFY bookmarksChanged)

public:
  explicit BookmarkManager(QObject *parent = nullptr);

  QVariantList bookmarks() const;

  Q_INVOKABLE void load();
  Q_INVOKABLE void addBookmark(const QString &name, const QString &path,
                               const QString &icon = "");
  Q_INVOKABLE void removeBookmark(const QString &path);

signals:
  void bookmarksChanged();

private:
  QVariantList m_bookmarks;
  QString getConfigPath() const;
  void save();
};
