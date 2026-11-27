#pragma once

#include "TabManager.hpp"
#include "files/DirCache.hpp"
#include "files/type.hpp"
#include <QAbstractListModel>
#include <QCache>
#include <QString>
#include <QThread>
#include <QVector>
#include <qqmlintegration.h>
#include <qtmetamacros.h>

class DirectoryLoader;

class FileListModel : public QAbstractListModel {
  Q_OBJECT
  QML_ELEMENT
  QML_SINGLETON

  Q_PROPERTY(int focusedRow READ focusedRow NOTIFY focusedRowChanged)

public:
  enum Roles {
    NameRole = Qt::UserRole + 1,
    IsDirRole,
    SizeRole,
    ModifiedRole,
    IconRole,
    SelectedRole
  };
  Q_ENUM(Roles)
  static FileListModel *instance();
  explicit FileListModel(QObject *parent = nullptr);
  ~FileListModel() override;

  Q_INVOKABLE void setPath(const QString &path);
  Q_INVOKABLE QVariantList getAvailableApps(const QString &filePath) const;

  Q_INVOKABLE bool createFolder(const QString &dirName);
  Q_INVOKABLE void setSettings(const FileViewSettings &settings);
  Q_INVOKABLE void syncWithTab();
  int focusedRow() const { return m_focusedRow; }
  Q_INVOKABLE void selectAll();
  Q_INVOKABLE void navigate(int targetRow, int modifiers = 0);
  Q_INVOKABLE int findNextByPrefix(const QString &prefix);
  Q_INVOKABLE void refresh();
  Q_INVOKABLE void setSelection(const QVector<int> &rows);

  int rowCount(const QModelIndex &parent = QModelIndex()) const override;
  QVariant data(const QModelIndex &index, int role) const override;
  QHash<int, QByteArray> roleNames() const override;
  Q_INVOKABLE void handleSelection(int row, Qt::KeyboardModifiers modifiers);
  Q_INVOKABLE void clearSelection();
  Q_INVOKABLE QStringList selectedPaths() const;
  Q_INVOKABLE QStringList selectedNames() const;
  Q_INVOKABLE void openFile(const QString &filePath);
  Q_INVOKABLE void setExtensionHandler(const QString &ext, const QString &appId,
                                       bool remember);
  Q_INVOKABLE bool launchDesktopEntry(const QString &desktopId,
                                      const QString &filePath) const;

private slots:
  void onLoadStarted(const QString &path);
  void onEntriesReady(const QVector<ItemEntery> &batch);
  void onLoadFinished(const QString &path, qint64 modifiedTime);
  void onLoadError(const QString &path, int errorCode,
                   const QString &errorMessage);
  void onCurrentTabChanged();

signals:
  void requestAppPicker(const QString &filePath, const QString &ext);
  void loadErrorNotify(const QString err);
  void focusedRowChanged();

private:
  QHash<QString, QString> m_extHandlers;

  QString associationsFilePath() const;
  void loadAssociations();
  bool saveAssociations() const;
  void applySortAndFilter();
  void ensureTabManagerConnected();

  int m_focusedRow = -1;
  bool m_tabManagerConnected = false;

  FileViewSettings m_settings;
  QVector<ItemEntery> m_items;
  QVector<int> m_visibleIndices;
  QString m_currentPath;
  QCache<QString, CachedListing> m_cache;

  DirectoryLoader *m_loader = nullptr;
  QThread m_workerThread;
  bool m_batchLoading = true;
};
