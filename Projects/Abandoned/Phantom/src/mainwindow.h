#pragma once

#include <QMainWindow>
#include <QProcess>
#include <QStringList>
#include <QTimer>

class QComboBox;
class QLabel;
class QLineEdit;
class QListWidget;
class QPushButton;

class MainWindow final : public QMainWindow
{
public:
    explicit MainWindow(QWidget *parent = nullptr);

private:
    enum class Backend { Unsupported, Kde, Gnome };

    void startDisplay();
    void stopDisplay();
    void refreshOutputs();

private:
    void setStatus(const QString &message, bool error = false);
    bool runKScreenDoctor(const QStringList &arguments, QString *error = nullptr);
    QStringList readGnomeOutputNames(QString *error = nullptr) const;
    Backend currentBackend() const;
    QString selectedOutputName() const;

    QLineEdit *nameEdit_ = nullptr;
    QComboBox *resolutionBox_ = nullptr;
    QComboBox *refreshBox_ = nullptr;
    QListWidget *outputsList_ = nullptr;
    QLabel *statusLabel_ = nullptr;
    QPushButton *startButton_ = nullptr;
    QPushButton *stopButton_ = nullptr;
    QProcess *virtualMonitor_ = nullptr;
    QTimer *modeTimer_ = nullptr;
    QString pendingOutput_;
    QString pendingMode_;
    QString pendingUnit_;
    int pendingWidth_ = 0;
    int pendingHeight_ = 0;
    int pendingRefresh_ = 0;
    int modeAttempts_ = 0;
    Backend backend_ = Backend::Unsupported;
    QStringList pendingExistingOutputs_;
};
