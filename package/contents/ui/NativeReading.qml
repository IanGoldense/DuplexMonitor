import QtQuick
import org.kde.ksysguard.sensors as Sensors

Sensors.SensorDataModel {
    id: root
    required property string path
    property bool closing: false
    signal received(var value, int cadence)
    signal interrupted()
    sensors: !closing && path ? [path] : []

    onDataChanged: function(first, last) {
        // The C++ signal also supplies roles. Its tooling metadata includes a
        // two-argument overload with the default role list omitted.
        const roles = arguments[2];
        if (!root.closing && roles && Array.from(roles).includes(Sensors.SensorDataModel.Value)) {
            const cadence = root.data(first, Sensors.SensorDataModel.UpdateInterval);
            root.received(root.data(first, Sensors.SensorDataModel.Value), cadence || 1000);
        }
    }
    onColumnsRemoved: if (!root.closing) root.interrupted()

    function stop() {
        // Clearing sensors unsubscribes and resets the model. Toggling enabled
        // as well would send a second unsubscribe for the same subscription.
        closing = true;
    }
}
