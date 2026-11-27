#include "ThumbnailImageProvider.hpp"
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQuickImageProvider>
#include <qqml.h>

class ThemeIconProvider : public QQuickImageProvider {
public:
  ThemeIconProvider() : QQuickImageProvider(QQuickImageProvider::Pixmap) {}

  QPixmap requestPixmap(const QString &id, QSize *size,
                        const QSize &requestedSize) override {
    const int w = requestedSize.width() > 0 ? requestedSize.width() : 32;
    const int h = requestedSize.height() > 0 ? requestedSize.height() : 32;
    if (size)
      *size = QSize(w, h);

    QIcon icon = QIcon::fromTheme(id);
    if (icon.isNull()) {
      icon = QIcon::fromTheme(QStringLiteral("application-x-executable"));
    }
    return icon.pixmap(w, h);
  }
};

int main(int argc, char *argv[]) {
  QGuiApplication app(argc, argv);

  app.setApplicationName("ciel-files");
  app.setOrganizationName("ciel");
  app.setDesktopFileName("org.ciel.files");

  QQmlApplicationEngine engine;

  engine.addImportPath("/home/k/projects/ciel/ciel-ui/build");

  engine.addImageProvider("thumbnail", new AsyncThumbnailProvider);
  engine.loadFromModule("Ciel.Files", "Main");

  if (QIcon::themeName().isEmpty()) {
    QIcon::setThemeName(QStringLiteral("Adwaita"));
  }
  engine.addImageProvider(QStringLiteral("theme"), new ThemeIconProvider());

  if (engine.rootObjects().isEmpty())
    return -1;

  return app.exec();
}
