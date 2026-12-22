// qylock loads Main.qml and supplies its SDDM-compatible context.
import QtQuick

AuthView {
    id: view

    readonly property string account: userModel.lastUser
    username: account

    onSubmit: password => {
        if (busy || !password || !account)
            return;
        errorText = "";
        busy = true;
        sddm.login(account, password, sessionModel.lastIndex);
    }
    onDismissError: errorText = ""
    onReboot: sddm.reboot()
    onPowerOff: sddm.powerOff()

    Connections {
        target: sddm
        function onLoginFailed(): void {
            view.busy = false;
            view.errorText = "Authentication failed";
        }
    }
}
