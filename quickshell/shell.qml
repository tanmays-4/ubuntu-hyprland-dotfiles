import Quickshell
import QtQuick

ShellRoot {
    // load these at startup so their shortcuts and timers always work
    property var keepLoaded: [RecordStore, NightLight, FocusStore, NotifStore]

    Variants {
        model: Quickshell.screens
        Wallpaper {}
    }

    Variants {
        model: Quickshell.screens
        Dashboard {}
    }

    Variants {
        model: Quickshell.screens
        Bar {}
    }

    Variants {
        model: Quickshell.screens
        Dock {}
    }

    OSD {}

    AppGrid {}

    QuickSettings {}

    Switcher {}
    
    Overview {}

    MediaPopup {}

    WindowMenu {}

    BatteryMenu {}

    SnapMenu {}

    TodoApp {}

    PowerMenu {}

    TaskManager {}

    NotifCenter {}

    FocusPanel {}

    Clipboard {}

    Cheatsheet {}

    WindowRules {}

    NotificationPopups {}
}
