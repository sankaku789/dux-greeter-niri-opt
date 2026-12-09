pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "GreetdEnv.js" as GreetdEnv
import qs.Services

Singleton {
    id: root
    readonly property var log: Log.scoped("GreetdMemory")

    readonly property string greetCfgDir: Quickshell.env("DMS_GREET_CFG_DIR") || "/var/cache/dms-greeter"
    readonly property string memoryFile: greetCfgDir + "/.local/state/memory.json"
    readonly property bool rememberLastSession: GreetdEnv.readBoolOverride(Quickshell.env, ["DMS_GREET_REMEMBER_LAST_SESSION", "DMS_SAVE_SESSION"], true, log)
    readonly property bool rememberLastUser: GreetdEnv.readBoolOverride(Quickshell.env, ["DMS_GREET_REMEMBER_LAST_USER", "DMS_SAVE_USERNAME"], true, log)

    property string lastSessionId: ""
    property string lastSessionDesktopId: ""
    property string lastSuccessfulUser: ""
    property var userSessions: ({})
    property bool memoryReady: false

    Component.onCompleted: {
        parseMemory(memoryFileView.text());
    }

    function parseMemory(content) {
        try {
            if (!content || !content.trim())
                return;
            const memory = JSON.parse(content);
            lastSessionId = rememberLastSession ? (memory.lastSessionId || "") : "";
            lastSessionDesktopId = rememberLastSession ? (memory.lastSessionDesktopId || "") : "";
            lastSuccessfulUser = rememberLastUser ? (memory.lastSuccessfulUser || "") : "";
            userSessions = rememberLastSession ? parseUserSessions(memory.userSessions) : {};
            if (!rememberLastSession || !rememberLastUser)
                saveMemory();
        } catch (e) {
            log.warn("Failed to parse greetd memory:", e);
        }
    }

    function parseUserSessions(raw) {
        const sessions = {};
        if (!raw || typeof raw !== "object")
            return sessions;
        for (const username in raw) {
            const entry = raw[username];
            const sessionId = typeof entry?.sessionId === "string" ? entry.sessionId : "";
            if (!sessionId)
                continue;
            sessions[username] = {
                sessionId: sessionId,
                desktopId: typeof entry.desktopId === "string" ? entry.desktopId : ""
            };
        }
        return sessions;
    }

    function sessionForUser(username) {
        if (!rememberLastSession || !username)
            return null;
        return userSessions[username] || null;
    }

    function saveMemory() {
        let memory = {};
        if (rememberLastSession && lastSessionId)
            memory.lastSessionId = lastSessionId;
        if (rememberLastSession && lastSessionDesktopId)
            memory.lastSessionDesktopId = lastSessionDesktopId;
        if (rememberLastSession && Object.keys(userSessions).length > 0)
            memory.userSessions = userSessions;
        if (rememberLastUser && lastSuccessfulUser)
            memory.lastSuccessfulUser = lastSuccessfulUser;
        memoryFileView.setText(JSON.stringify(memory, null, 2));
    }

    function _applyLastSession(id, desktopId, username) {
        if (!rememberLastSession) {
            if (lastSessionId !== "" || lastSessionDesktopId !== "" || Object.keys(userSessions).length > 0) {
                lastSessionId = "";
                lastSessionDesktopId = "";
                userSessions = {};
                return true;
            }
            return false;
        }
        const nextId = id || "";
        const nextDesktopId = nextId ? (desktopId || "") : "";
        let dirty = lastSessionId !== nextId || lastSessionDesktopId !== nextDesktopId;
        lastSessionId = nextId;
        lastSessionDesktopId = nextDesktopId;
        if (username && nextId) {
            const prev = userSessions[username];
            if (!prev || prev.sessionId !== nextId || prev.desktopId !== nextDesktopId) {
                const sessions = Object.assign({}, userSessions);
                sessions[username] = {
                    sessionId: nextId,
                    desktopId: nextDesktopId
                };
                userSessions = sessions;
                dirty = true;
            }
        }
        return dirty;
    }

    function _applyLastSuccessfulUser(username) {
        const nextUser = rememberLastUser ? (username || "") : "";
        if (lastSuccessfulUser === nextUser)
            return false;
        lastSuccessfulUser = nextUser;
        return true;
    }

    function setLastSession(id, desktopId, username) {
        if (_applyLastSession(id, desktopId, username))
            saveMemory();
    }

    function setLastSuccessfulUser(username) {
        if (_applyLastSuccessfulUser(username))
            saveMemory();
    }

    // Applies both session and user updates and performs at most one synchronous write if anything changed.
    function commitLoginState(saveSession, sessionId, desktopId, saveUser, username) {
        const sessionDirty = saveSession
            ? _applyLastSession(sessionId, desktopId, username)
            : (lastSessionId !== "" || lastSessionDesktopId !== "" ? _applyLastSession("", "", "") : false);
        const userDirty = saveUser
            ? _applyLastSuccessfulUser(username)
            : (lastSuccessfulUser !== "" ? _applyLastSuccessfulUser("") : false);
        if (sessionDirty || userDirty)
            saveMemory();
    }

    FileView {
        id: memoryFileView
        path: root.memoryFile
        blockLoading: false
        blockWrites: true
        atomicWrites: true
        watchChanges: false
        printErrors: false
        onLoaded: {
            parseMemory(memoryFileView.text());
            root.memoryReady = true;
        }
        onLoadFailed: {
            root.memoryReady = true;
        }
    }
}
