#include "mainwindow.h"

#include <QComboBox>
#include <QFormLayout>
#include <QGroupBox>
#include <QHBoxLayout>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLabel>
#include <QLineEdit>
#include <QListWidget>
#include <QMessageBox>
#include <QPushButton>
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>
#include <QVBoxLayout>
#include <QWidget>

MainWindow::MainWindow(QWidget *parent) : QMainWindow(parent)
{
    setWindowTitle("Phantom — Virtual Displays");
    setMinimumSize(520, 430);
    backend_ = currentBackend();

    auto *central = new QWidget(this);
    auto *layout = new QVBoxLayout(central);
    auto *intro = new QLabel(
        "Create a virtual display for remote play and streaming.\n"
        "KDE Plasma uses KRFB and KScreen; GNOME uses Mutter and vmon.", central);
    intro->setWordWrap(true);
    layout->addWidget(intro);

    auto *settings = new QGroupBox("New virtual display", central);
    auto *form = new QFormLayout(settings);
    nameEdit_ = new QLineEdit("Stream", settings);
    nameEdit_->setMaxLength(32);
    nameEdit_->setToolTip("Letters, numbers, hyphens, and underscores only.");
    resolutionBox_ = new QComboBox(settings);
    resolutionBox_->setEditable(true);
    resolutionBox_->addItems({"1920x1080", "2560x1440", "3840x2160", "1280x720", "1600x900"});
    refreshBox_ = new QComboBox(settings);
    refreshBox_->setEditable(true);
    refreshBox_->addItems({"60", "75", "90", "120", "144", "165", "240"});
    form->addRow("Display name", nameEdit_);
    form->addRow("Resolution", resolutionBox_);
    form->addRow("Refresh rate (Hz)", refreshBox_);
    layout->addWidget(settings);

    auto *actions = new QHBoxLayout;
    startButton_ = new QPushButton("Create display", central);
    stopButton_ = new QPushButton("Stop selected", central);
    auto *refreshButton = new QPushButton("Refresh list", central);
    actions->addWidget(startButton_);
    actions->addWidget(stopButton_);
    actions->addWidget(refreshButton);
    layout->addLayout(actions);

    outputsList_ = new QListWidget(central);
    outputsList_->setToolTip("KScreen outputs currently visible to the compositor.");
    layout->addWidget(new QLabel("Active outputs", central));
    layout->addWidget(outputsList_, 1);
    statusLabel_ = new QLabel("Ready", central);
    statusLabel_->setWordWrap(true);
    layout->addWidget(statusLabel_);
    setCentralWidget(central);

    modeTimer_ = new QTimer(this);
    modeTimer_->setInterval(750);
    connect(startButton_, &QPushButton::clicked, this, &MainWindow::startDisplay);
    connect(stopButton_, &QPushButton::clicked, this, &MainWindow::stopDisplay);
    connect(refreshButton, &QPushButton::clicked, this, &MainWindow::refreshOutputs);
    connect(modeTimer_, &QTimer::timeout, this, [this] {
        if (backend_ == Backend::Gnome) {
            QString error;
            const QStringList outputs = readGnomeOutputNames(&error);
            for (const QString &output : outputs) {
                if (output.startsWith("Meta-") && !pendingExistingOutputs_.contains(output)) {
                    QSettings settings;
                    settings.setValue("gnome/managed/" + output, pendingUnit_);
                    modeTimer_->stop();
                    setStatus("Created " + output + " at " + pendingMode_ + " @ " + QString::number(pendingRefresh_) + " Hz.");
                    refreshOutputs();
                    return;
                }
            }
            if (++modeAttempts_ >= 20) {
                modeTimer_->stop();
                setStatus(error.isEmpty()
                              ? "The GNOME virtual display did not appear. Check that vmon and Mutter's virtual monitor API are available."
                              : "Could not inspect GNOME outputs: " + error,
                          true);
            }
            return;
        }

        QString error;
        const QString custom = QString("output.%1.addCustomMode.%2.%3.%4.full")
                                   .arg(pendingOutput_).arg(pendingWidth_).arg(pendingHeight_)
                                   .arg(pendingRefresh_ * 1000);
        if (runKScreenDoctor({custom}, &error)) {
            const QString mode = QString("output.%1.mode.%2@%3")
                                     .arg(pendingOutput_).arg(pendingMode_).arg(pendingRefresh_);
            if (!runKScreenDoctor({mode}, &error)) {
                modeTimer_->stop();
                setStatus("Display created, but the requested mode could not be selected: " + error, true);
                refreshOutputs();
                return;
            }
            modeTimer_->stop();
            setStatus(QString("Created %1 at %2 @ %3 Hz.").arg(pendingOutput_, pendingMode_).arg(pendingRefresh_));
            refreshOutputs();
            return;
        }
        if (++modeAttempts_ >= 12) {
            modeTimer_->stop();
            setStatus("Display started, but KWin did not expose it in time. Refresh the list and retry the mode if needed. " + error, true);
            refreshOutputs();
        }
    });
    refreshOutputs();
}

void MainWindow::startDisplay()
{
    if (modeTimer_->isActive() || (virtualMonitor_ && virtualMonitor_->state() != QProcess::NotRunning)) {
        setStatus("A display is already being created.", true);
        return;
    }
    backend_ = currentBackend();
    if (qEnvironmentVariable("XDG_SESSION_TYPE") != "wayland" || backend_ == Backend::Unsupported) {
        QMessageBox::warning(this, "Unsupported desktop", "Phantom supports KDE Plasma and GNOME Wayland sessions.");
        return;
    }
    if (backend_ == Backend::Gnome &&
        (QStandardPaths::findExecutable("vmon").isEmpty() || QStandardPaths::findExecutable("gdctl").isEmpty())) {
        QMessageBox::warning(this, "GNOME backend unavailable",
                             "GNOME virtual displays require the vmon helper and Mutter's gdctl command. See the README for setup details.");
        return;
    }
    if (backend_ == Backend::Kde &&
        (QStandardPaths::findExecutable("krfb-virtualmonitor").isEmpty() ||
         QStandardPaths::findExecutable("kscreen-doctor").isEmpty())) {
        QMessageBox::warning(this, "KDE backend unavailable",
                             "KDE virtual displays require krfb-virtualmonitor and kscreen-doctor.");
        return;
    }

    const QString name = nameEdit_->text().trimmed();
    static const QRegularExpression validName("^[A-Za-z0-9_-]{1,32}$");
    const auto resolution = QRegularExpression("^(\\d{3,5})x(\\d{3,5})$").match(resolutionBox_->currentText().trimmed());
    bool refreshOk = false;
    const int refresh = refreshBox_->currentText().trimmed().toInt(&refreshOk);
    if (!validName.match(name).hasMatch() || !resolution.hasMatch() || !refreshOk || refresh < 24 || refresh > 360) {
        setStatus("Enter a valid name, resolution (for example 1920x1080), and refresh rate from 24 to 360 Hz.", true);
        return;
    }

    const QString displayName = "Phantom-" + name;
    pendingOutput_ = "Virtual-" + displayName;
    pendingUnit_ = "phantom-vdisplay-" + displayName;
    for (int i = 0; i < outputsList_->count(); ++i) {
        if (outputsList_->item(i)->text().contains(pendingOutput_)) {
            setStatus("A virtual output with that name already exists. Choose another name or stop the existing display.", true);
            return;
        }
    }
    if (backend_ == Backend::Gnome) {
        QSettings settings;
        settings.beginGroup("gnome/managed");
        bool alreadyManaged = false;
        for (const QString &key : settings.childKeys()) {
            if (settings.value(key).toString() == pendingUnit_) alreadyManaged = true;
        }
        settings.endGroup();
        if (alreadyManaged) {
            setStatus("A GNOME display with that name is already managed. Stop it first or choose another name.", true);
            return;
        }
    }
    pendingWidth_ = resolution.captured(1).toInt();
    pendingHeight_ = resolution.captured(2).toInt();
    if (pendingWidth_ < 320 || pendingWidth_ > 16384 || pendingHeight_ < 200 || pendingHeight_ > 16384) {
        setStatus("Resolution must be between 320x200 and 16384x16384.", true);
        return;
    }
    pendingMode_ = QString("%1x%2").arg(pendingWidth_).arg(pendingHeight_);
    pendingRefresh_ = refresh;
    modeAttempts_ = 0;
    pendingExistingOutputs_.clear();
    if (backend_ == Backend::Gnome) {
        QString error;
        pendingExistingOutputs_ = readGnomeOutputNames(&error);
        if (!error.isEmpty()) {
            setStatus("Cannot inspect GNOME outputs: " + error, true);
            return;
        }
    }

    virtualMonitor_ = new QProcess(this);
    virtualMonitor_->setProgram("systemd-run");
    if (backend_ == Backend::Kde) {
        virtualMonitor_->setArguments({"--user", "--unit=" + pendingUnit_, "--collect",
                                       QStandardPaths::findExecutable("krfb-virtualmonitor"), "--name", displayName,
                                       "--resolution", pendingMode_});
    } else {
        virtualMonitor_->setArguments({"--user", "--unit=" + pendingUnit_, "--collect",
                                       QStandardPaths::findExecutable("vmon"),
                                       pendingMode_ + "@" + QString::number(refresh) + "*"});
    }
    connect(virtualMonitor_, &QProcess::errorOccurred, this, [this](QProcess::ProcessError) {
        setStatus("Could not start a user service. Install systemd and the display backend required by this desktop.", true);
    });
    connect(virtualMonitor_, &QProcess::started, this, [this] {
        setStatus("Display service started; waiting for KWin to register the output…");
        modeTimer_->start();
    });
    connect(virtualMonitor_, &QProcess::finished, this, [this](int exitCode, QProcess::ExitStatus) {
        if (exitCode != 0) {
            if (modeTimer_->isActive()) modeTimer_->stop();
            setStatus("systemd-run could not start the virtual display service. Check the user journal for details.", true);
        }
        refreshOutputs();
        virtualMonitor_->deleteLater();
        virtualMonitor_ = nullptr;
    });
    virtualMonitor_->start();
}

void MainWindow::stopDisplay()
{
    const QString output = selectedOutputName();
    QString unit;
    if (backend_ == Backend::Kde && output.startsWith("Virtual-Phantom-")) {
        unit = "phantom-vdisplay-" + output.mid(QString("Virtual-").size());
    } else if (backend_ == Backend::Gnome) {
        QSettings settings;
        unit = settings.value("gnome/managed/" + output).toString();
    }
    if (!unit.startsWith("phantom-vdisplay-")) {
        setStatus("Select a Phantom-managed virtual display. Physical and unrelated outputs cannot be stopped here.", true);
        return;
    }
    QProcess service;
    service.start("systemctl", {"--user", "stop", unit + ".service"});
    if (!service.waitForStarted(1500) || !service.waitForFinished(5000) || service.exitCode() != 0) {
        setStatus("Could not stop the Phantom display service. Check that the user service is running.", true);
        return;
    }
    if (backend_ == Backend::Gnome) {
        QSettings settings;
        settings.remove("gnome/managed/" + output);
    }
    setStatus("Disabled " + output + ".");
    refreshOutputs();
}

bool MainWindow::runKScreenDoctor(const QStringList &arguments, QString *error)
{
    QProcess process;
    process.start("kscreen-doctor", arguments);
    if (!process.waitForStarted(1500) || !process.waitForFinished(4000)) {
        if (error) *error = "kscreen-doctor could not run or timed out.";
        process.kill();
        return false;
    }
    if (process.exitCode() != 0) {
        if (error) *error = QString::fromLocal8Bit(process.readAllStandardError()).trimmed();
        return false;
    }
    return true;
}

void MainWindow::refreshOutputs()
{
    backend_ = currentBackend();
    if (backend_ == Backend::Gnome) {
        QString error;
        const QStringList names = readGnomeOutputNames(&error);
        if (!error.isEmpty()) {
            setStatus("Cannot read GNOME outputs. Make sure gdctl is available in this Wayland session.", true);
            return;
        }
        QSettings settings;
        outputsList_->clear();
        int id = 1;
        for (const QString &name : names) {
            const bool managed = settings.contains("gnome/managed/" + name);
            const QString detail = managed ? "Phantom virtual display" :
                                   name.startsWith("Meta-") ? "GNOME virtual display" : "Connected display";
            outputsList_->addItem(QString("Output: %1 %2  connected  %3").arg(id++).arg(name, detail));
        }
        settings.beginGroup("gnome/managed");
        for (const QString &managedOutput : settings.childKeys()) {
            if (!names.contains(managedOutput)) settings.remove(managedOutput);
        }
        settings.endGroup();
        if (outputsList_->count() == 0) outputsList_->addItem("No outputs found");
        return;
    }

    if (backend_ != Backend::Kde) {
        setStatus("This desktop session is not supported. Use KDE Plasma or GNOME on Wayland.", true);
        return;
    }

    QProcess process;
    process.start("kscreen-doctor", {"-j"});
    const bool jsonCommandOk = process.waitForStarted(1500) && process.waitForFinished(4000) && process.exitCode() == 0;
    const QJsonDocument document = jsonCommandOk
        ? QJsonDocument::fromJson(process.readAllStandardOutput())
        : QJsonDocument();
    const QJsonArray jsonOutputs = document.isObject() ? document.object().value("outputs").toArray() : QJsonArray();

    outputsList_->clear();
    if (!jsonOutputs.isEmpty()) {
        for (const QJsonValue &value : jsonOutputs) {
            const QJsonObject output = value.toObject();
            const QString name = output.value("name").toString();
            if (name.isEmpty()) continue;

            QString entry = QString("Output: %1 %2")
                                .arg(output.value("id").toVariant().toString(), name);
            if (output.value("enabled").toBool()) entry += "  enabled";
            if (output.value("connected").toBool()) entry += "  connected";

            const QString currentModeId = output.value("currentModeId").toString();
            for (const QJsonValue &modeValue : output.value("modes").toArray()) {
                const QJsonObject mode = modeValue.toObject();
                if (mode.value("id").toString() == currentModeId) {
                    entry += "  current mode: " + mode.value("name").toString();
                    break;
                }
            }
            outputsList_->addItem(entry);
        }
    } else {
        // Fall back to text output for older KScreen versions without JSON.
        QProcess textProcess;
        textProcess.start("kscreen-doctor", {"-o"});
        if (!textProcess.waitForStarted(1500) || !textProcess.waitForFinished(4000) || textProcess.exitCode() != 0) {
            setStatus("Cannot read outputs. Make sure kscreen-doctor is installed and this is a KDE session.", true);
            return;
        }
        QString output = QString::fromLocal8Bit(textProcess.readAllStandardOutput());
        output.remove(QRegularExpression("\\x1B\\[[0-?]*[ -/]*[@-~]"));
        const auto lines = output.split('\n');
        for (int i = 0; i < lines.size(); ++i) {
            if (!lines[i].startsWith("Output:")) continue;
            QString entry = lines[i].trimmed();
            int j = i + 1;
            while (j < lines.size() && !lines[j].startsWith("Output:")) {
                if (lines[j].contains(" connected") || lines[j].contains(" enabled") || lines[j].contains("Modes:"))
                    entry += "  " + lines[j].trimmed();
                ++j;
            }
            outputsList_->addItem(entry);
        }
    }
    if (outputsList_->count() == 0) outputsList_->addItem("No outputs found");
}

QString MainWindow::selectedOutputName() const
{
    const auto *item = outputsList_->currentItem();
    if (!item) return {};
    const auto match = QRegularExpression("^Output: \\d+ (\\S+)").match(item->text());
    return match.hasMatch() ? match.captured(1) : QString();
}

MainWindow::Backend MainWindow::currentBackend() const
{
    const QString desktop = qEnvironmentVariable("XDG_CURRENT_DESKTOP");
    if (desktop.contains("KDE", Qt::CaseInsensitive)) return Backend::Kde;
    if (desktop.contains("GNOME", Qt::CaseInsensitive)) return Backend::Gnome;
    return Backend::Unsupported;
}

QStringList MainWindow::readGnomeOutputNames(QString *error) const
{
    QProcess process;
    process.start("gdctl", {"show"});
    if (!process.waitForStarted(1500) || !process.waitForFinished(4000)) {
        if (error) *error = "gdctl could not run or timed out.";
        process.kill();
        return {};
    }
    if (process.exitCode() != 0) {
        if (error) *error = QString::fromLocal8Bit(process.readAllStandardError()).trimmed();
        return {};
    }
    QString text = QString::fromLocal8Bit(process.readAllStandardOutput());
    text.remove(QRegularExpression("\\x1B\\[[0-?]*[ -/]*[@-~]"));
    const QRegularExpression monitorPattern("\\bMonitor\\s+(\\S+)\\s*\\(");
    QStringList names;
    auto matches = monitorPattern.globalMatch(text);
    while (matches.hasNext()) {
        const QString name = matches.next().captured(1);
        if (!names.contains(name)) names.push_back(name);
    }
    return names;
}

void MainWindow::setStatus(const QString &message, bool error)
{
    statusLabel_->setText(message);
    statusLabel_->setStyleSheet(error ? "color: #b42318" : "");
}
