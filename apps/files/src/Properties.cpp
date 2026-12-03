#include "Properties.hpp"
#include <QtConcurrent>
#include <qcontainerfwd.h>
#include <qdiriterator.h>
#include <qfileinfo.h>
#include <qfuturewatcher.h>
#include <qobject.h>
#include <qtmetamacros.h>

PropoertieHelper::PropoertieHelper(QObject *parent) : QObject(parent) {
  connect(&m_watcher, &QFutureWatcher<QVariantMap>::finished, this, [this]() {
    if (!m_watcher.isCanceled()) {
      QVariantMap result = m_watcher.result();
      if (result.contains("error")) {
        emit error(result["error"].toString());
      } else {
        emit finished(result["bytes"].toLongLong(), result["files"].toInt(),
                      result["folders"].toInt());
      }
    }
    setRunning(false);
  });
}

void PropoertieHelper::computeFolderProperties(const QString &path) {
  if (m_running)
    cancel();

  setRunning(true);
  int currentGen = m_generation.loadAcquire() + 1;
  m_generation.storeRelease(currentGen);

  QFuture<QVariantMap> future = QtConcurrent::run([path, currentGen, this]() {
    QVariantMap result;
    qint64 totalBytes = 0;
    int fileCount = 0;
    int folderCount = 0;
    QDirIterator it(
        path, QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot | QDir::Hidden,
        QDirIterator::Subdirectories);
    while (it.hasNext()) {
      if (m_generation.loadAcquire() != currentGen) {
        result["error"] = "Canceled";
        return result;
      }
      it.next();
      QFileInfo info = it.fileInfo();
      if (info.isFile()) {
        totalBytes += info.size();
        fileCount++;
      } else {
        folderCount++;
      }
    }
    result["bytes"] = totalBytes;
    result["files"] = fileCount;
    result["folders"] = folderCount;
    return result;
  });
  m_watcher.setFuture(future);
}

void PropoertieHelper::setRunning(bool running) {
  m_running = running;
  emit runningChanged();
}

void PropoertieHelper::cancel() {
  if (!m_running)
    return;

  m_generation.fetchAndAddOrdered(1);
  m_watcher.cancel();

  m_running = false;
  emit runningChanged();
}

QVariantMap PropoertieHelper::getFileTimestamps(const QString &path) {
  QVariantMap map;
  QFileInfo info(path);
  if (info.exists()) {
    QLocale locale = QLocale::system();

    auto formatTime = [&locale](const QDateTime &dt) -> QString {
      return dt.isValid() ? locale.toString(dt, QLocale::ShortFormat)
                          : "Unknown";
    };

    map["created"] = formatTime(info.birthTime());
    map["modified"] = formatTime(info.lastModified());
    map["accessed"] = formatTime(info.lastRead());
  } else {
    map["created"] = "Unknown";
    map["modified"] = "Unknown";
    map["accessed"] = "Unknown";
  }
  return map;
}
