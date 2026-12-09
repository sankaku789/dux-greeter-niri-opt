pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root

    // Avoid socket-activating pipewire/wireplumber (and Bluetooth A2DP endpoints)
    // under the greeter user unless explicitly opted in.
    readonly property bool audioEnabled: Quickshell.env("DMS_GREET_ENABLE_AUDIO") === "1"
    readonly property var sink: audioEnabled ? Pipewire.defaultAudioSink : null
    readonly property bool sinkSilent: !!sink?.audio && (sink.audio.muted || sink.audio.volume === 0)
    readonly property string sinkVolumeIconName: {
        const audio = sink?.audio;
        if (!audio)
            return "volume_up";
        if (audio.muted)
            return "volume_off";
        if (audio.volume === 0)
            return "volume_mute";
        return audio.volume * 100 < 33 ? "volume_down" : "volume_up";
    }

    Loader {
        active: root.audioEnabled
        sourceComponent: Component {
            PwObjectTracker {
                objects: root.sink ? [root.sink] : []
            }
        }
    }
}
