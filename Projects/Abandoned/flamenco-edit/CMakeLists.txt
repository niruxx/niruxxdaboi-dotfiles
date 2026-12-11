cmake_minimum_required(VERSION 3.21)

project(flamenco-edit VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# 6.7: variable font axes for the Material Symbols fill / weight
find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 Network)
# the syntax definitions (300+ languages) Kate and KDevelop use; Qt-only, no Plasma
find_package(KF6SyntaxHighlighting REQUIRED)

qt_standard_project_setup(REQUIRES 6.5)
if(QT_KNOWN_POLICY_QTP0004)
    qt_policy(SET QTP0004 NEW)
endif()

qt_add_executable(flamenco-edit
    src/main.cpp
    src/shelltheme.h src/shelltheme.cpp
    src/highlighter.h src/highlighter.cpp
    src/document.h src/document.cpp
    src/linegutter.h src/linegutter.cpp
    src/app.h src/app.cpp
)

# Material Symbols and Google Sans, the same fonts as the shell
# (tools/subset-fonts.py makes them small enough to embed)
qt_add_resources(flamenco-edit "data"
    PREFIX "/"
    FILES
        data/palettes.json
        data/icons.json
        data/fonts/MaterialSymbolsRounded.ttf
        data/fonts/GoogleSansFlex.ttf
        data/fonts/GoogleSansCode.ttf
)

set(QML_FILES
    qml/Main.qml
    qml/Theme.qml
    qml/TitleBar.qml
    qml/TabStrip.qml
    qml/Editor.qml
    qml/FindBar.qml
    qml/StatusBar.qml
    qml/Sidebar.qml
    qml/Welcome.qml
    qml/LanguagePicker.qml
    qml/PreferencesDialog.qml
    qml/Dialogs.qml
    qml/ResizeEdges.qml
    qml/Widgets/Anim.qml
    qml/Widgets/CAnim.qml
    qml/Widgets/FText.qml
    qml/Widgets/FIcon.qml
    qml/Widgets/StateLayer.qml
    qml/Widgets/FButton.qml
    qml/Widgets/FIconButton.qml
    qml/Widgets/FTextField.qml
    qml/Widgets/FSegmented.qml
    qml/Widgets/FSwitch.qml
    qml/Widgets/FMenu.qml
    qml/Widgets/FMenuItem.qml
    qml/Widgets/MenuSeparatorLine.qml
    qml/Widgets/FDialog.qml
    qml/Widgets/FScrollBar.qml
    qml/Widgets/SmoothWheel.qml
    qml/Widgets/Toast.qml
    qml/Widgets/Shadow.qml
)

set_source_files_properties(qml/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

qt_add_qml_module(flamenco-edit
    URI Flamenco.Edit
    VERSION 1.0
    QML_FILES ${QML_FILES}
)

target_compile_definitions(flamenco-edit PRIVATE
    FLAMENCO_EDIT_VERSION="${PROJECT_VERSION}"
)

target_link_libraries(flamenco-edit PRIVATE
    Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Network
    KF6::SyntaxHighlighting
)

include(GNUInstallDirs)
install(TARGETS flamenco-edit RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES data/flamenco-edit.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES data/flamenco-edit.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
# licenses of the fonts compiled in: Material Symbols (Apache-2.0), Google Sans (OFL-1.1)
install(FILES
    data/fonts/MaterialSymbols-LICENSE.txt
    data/fonts/GoogleSansFlex-OFL.txt
    data/fonts/GoogleSansCode-OFL.txt
    DESTINATION ${CMAKE_INSTALL_DATADIR}/licenses/flamenco-edit)
