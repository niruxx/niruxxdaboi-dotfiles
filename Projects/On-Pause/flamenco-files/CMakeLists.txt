cmake_minimum_required(VERSION 3.21)

project(flamenco-files VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# 6.7: variable font axes for the Material Symbols fill / weight
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 Concurrent)

qt_standard_project_setup(REQUIRES 6.5)
if(QT_KNOWN_POLICY_QTP0004)
    qt_policy(SET QTP0004 NEW)
endif()

qt_add_executable(flamenco-files
    src/main.cpp
    src/shelltheme.h src/shelltheme.cpp
    src/foldermodel.h src/foldermodel.cpp
    src/fileops.h src/fileops.cpp
    src/places.h src/places.cpp
    src/thumbnails.h src/thumbnails.cpp
    src/apps.h src/apps.cpp
)

# compiled in, so icons and type look right on any desktop, with or without the
# shell (tools/subset-fonts.py makes the fonts small enough to embed)
qt_add_resources(flamenco-files "data"
    PREFIX "/"
    FILES
        data/palettes.json
        data/icons.json
        data/flamenco-files.svg
        data/fonts/MaterialSymbolsRounded.ttf
        data/fonts/GoogleSansFlex.ttf
        data/fonts/GoogleSansCode.ttf
)

set(QML_FILES
    qml/Main.qml
    qml/Theme.qml
    qml/Browser.qml
    qml/Sidebar.qml
    qml/PathBar.qml
    qml/FileGrid.qml
    qml/FileList.qml
    qml/FileIcon.qml
    qml/FileItem.qml
    qml/LoadingIndicator.qml
    qml/ContextMenu.qml
    qml/StatusBar.qml
    qml/TabStrip.qml
    qml/TitleBar.qml
    qml/ResizeEdges.qml
    qml/Jobs.qml
    qml/Dialogs.qml
    qml/PropertiesDialog.qml
    qml/Widgets/Anim.qml
    qml/Widgets/CAnim.qml
    qml/Widgets/FText.qml
    qml/Widgets/FIcon.qml
    qml/Widgets/StateLayer.qml
    qml/Widgets/FButton.qml
    qml/Widgets/FIconButton.qml
    qml/Widgets/FTextField.qml
    qml/Widgets/FSegmented.qml
    qml/Widgets/FMenu.qml
    qml/Widgets/FMenuItem.qml
    qml/Widgets/MenuSeparatorLine.qml
    qml/Widgets/FDialog.qml
    qml/Widgets/FScrollBar.qml
    qml/Widgets/SmoothWheel.qml
    qml/Widgets/Toast.qml
    qml/Widgets/Shadow.qml
    qml/Widgets/AppIcon.qml
)

set_source_files_properties(qml/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

qt_add_qml_module(flamenco-files
    URI Flamenco.Files
    VERSION 1.0
    QML_FILES ${QML_FILES}
)

target_compile_definitions(flamenco-files PRIVATE FLAMENCO_FILES_VERSION="${PROJECT_VERSION}")

target_link_libraries(flamenco-files PRIVATE
    Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Concurrent
)

include(GNUInstallDirs)
install(TARGETS flamenco-files RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES data/flamenco-files.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
# licenses of the fonts compiled in: Material Symbols (Apache-2.0), Google Sans (OFL-1.1)
install(FILES
    data/fonts/MaterialSymbols-LICENSE.txt
    data/fonts/GoogleSansFlex-OFL.txt
    data/fonts/GoogleSansCode-OFL.txt
    DESTINATION ${CMAKE_INSTALL_DATADIR}/licenses/flamenco-files)
install(FILES data/flamenco-files.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
