#pragma once

#include <QFutureWatcher>
#include <QtQml/qqmlregistration.h>
#include <qobject.h>
#include <qtmetamacros.h>
#include <qtypes.h>

class PropoertieHelper : public QObject {
  Q_OBJECT
  QML_ELEMENT
  Q_PROPERTY(bool running READ running NOTIFY runningChanged)
public:
  explicit PropoertieHelper(QObject *parent = nullptr);
  bool running() const { return m_running; };

  Q_INVOKABLE void computeFolderProperties(const QString &path);
  Q_INVOKABLE QVariantMap getFileTimestamps(const QString &path);
  Q_INVOKABLE void cancel();
signals:
  void runningChanged();
  void finished(qint64 totalBytes, int fileCount, int subFolderCount);
  void error(const QString &message);

private:
  QFutureWatcher<QVariantMap> m_watcher;
  QAtomicInt m_generation{0};
  bool m_running = false;

  void setRunning(bool running);
};
