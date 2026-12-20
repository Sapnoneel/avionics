import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications

PanelWindow {
    id: osdWindow

    anchors {
        top: true
        right: true
    }
    margins {
        top: 20
        right: 20
    }

    implicitWidth: 340
    implicitHeight: column.implicitHeight
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    Column {
        id: column
        width: parent.width
        spacing: 8

        Repeater {
            model: NotificationsBridge.notifModel

            Item {
                id: toastRoot
                width: column.width
                height: model.screenVisible ? contentCol.implicitHeight + 28 : 0
                clip: true
                enabled: model.screenVisible

                Behavior on height {
                    NumberAnimation {
                        duration: Theme.durNormal
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.curveOut
                    }
                }

                //hovering a toast pauses its auto-dismiss
                HoverHandler { id: hov }

                readonly property int thisId: model.notifId
                readonly property var thisActions: JSON.parse(model.actionsJson)
                readonly property bool autoHideEnabled: model.urgency !== NotificationUrgency.Critical
                readonly property int autoDuration: (model.expireTimeout > 0) ? model.expireTimeout : 8000
                readonly property int totalActionButtons: thisActions.length + (model.body.length > 100 ? 1 : 0) + 1

                NotificationFrame {
                    anchors.fill: parent
                    accentColor: model.urgency === NotificationUrgency.Critical ? Theme.hudHot : Theme.hud
                    glowColor: model.urgency === NotificationUrgency.Critical ? Theme.hudHot : Theme.hudMute
                }

                Column {
                    id: contentCol
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 14
                    spacing: 8

                    Item {
                        width: parent.width
                        height: headerRow.implicitHeight

                        Row {
                            id: headerRow
                            width: parent.width
                            spacing: 10

                            Rectangle {
                                width: 36
                                height: 36
                                color: Theme.hudBg
                                border.color: Theme.hud
                                border.width: 1
                                anchors.verticalCenter: parent.verticalCenter

                                Image {
                                    anchors.centerIn: parent
                                    width: 24
                                    height: 24
                                    source: model.image
                                }
                            }

                            Column {
                                width: parent.width - 46
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                Text {
                                    text: model.appName.toUpperCase() + " · " + Qt.formatTime(new Date(model.receivedAt), "hh:mm:ss")
                                    font.family: "monospace"
                                    font.pixelSize: 10
                                    color: Theme.hud
                                }
                                Text {
                                    text: model.summary
                                    color: "white"
                                    font.bold: true
                                }
                                Text {
                                    text: model.body
                                    color: "#ccc"
                                    wrapMode: Text.WordWrap
                                    width: parent.width
                                    maximumLineCount: model.expanded ? -1 : 2
                                    elide: model.expanded ? Text.ElideNone : Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                NotificationsBridge.openNotification(toastRoot.thisId)
                                NotificationsBridge.dismiss(toastRoot.thisId)
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 6

                        property real buttonWidth: (width - spacing * (toastRoot.totalActionButtons - 1)) / toastRoot.totalActionButtons

                        Repeater {
                            model: toastRoot.thisActions

                            Rectangle {
                                width: parent.buttonWidth
                                height: 24
                                color: Theme.hudBg
                                border.color: Theme.hud
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.text
                                    color: Theme.hudText
                                    font.pixelSize: 11
                                    font.family: "monospace"
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        NotificationsBridge.invokeAction(toastRoot.thisId, modelData.identifier)
                                        NotificationsBridge.dismiss(toastRoot.thisId)
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: model.body.length > 100
                            width: visible ? parent.buttonWidth : 0
                            height: 24
                            color: Theme.hudBg
                            border.color: Theme.hud
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: model.expanded ? "⤡" : "⤢"
                                color: Theme.hudText
                                font.pixelSize: 11
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: NotificationsBridge.setExpanded(toastRoot.thisId, !model.expanded)
                            }
                        }

                        Rectangle {
                            width: parent.buttonWidth
                            height: 24
                            color: Theme.hudBg
                            border.color: Theme.hud
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                color: Theme.hudText
                                font.pixelSize: 11
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: NotificationsBridge.dismiss(toastRoot.thisId)
                            }
                        }
                    }

                    Rectangle {
                        id: progressBar
                        visible: toastRoot.autoHideEnabled
                        property real remainingFraction: 1.0
                        width: parent.width * remainingFraction
                        height: 2
                        color: Theme.hud

                        NumberAnimation on remainingFraction {
                            from: 1.0
                            to: 0.0
                            duration: toastRoot.autoDuration
                            running: toastRoot.autoHideEnabled
                            paused: toastRoot.autoHideEnabled && model.screenVisible && hov.hovered
                            onStopped: NotificationsBridge.setScreenVisible(toastRoot.thisId, false)
                        }
                    }
                }

                property bool everShow: false
                readonly property bool shown: everShow && model.screenVisible

                transformOrigin: Item.TopRight
                scale: shown ? 1.0 : Theme.popScale
                opacity: shown ? 1.0 : 0.0
                transform: Translate {
                    x: toastRoot.shown ? 0 : 28
                    Behavior on x {
                        NumberAnimation {
                            duration: toastRoot.shown ? Theme.durSlow : Theme.durNormal
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: toastRoot.shown ? Theme.curveOut : Theme.curveIn
                        }
                    }
                }

                Behavior on scale {
                    NumberAnimation {
                        duration: toastRoot.shown ? Theme.durSlow : Theme.durNormal
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: toastRoot.shown ? Theme.curveOut : Theme.curveIn
                    }
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: toastRoot.shown ? Theme.durSlow : Theme.durNormal
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: toastRoot.shown ? Theme.curveOut : Theme.curveIn 
                    }
                }

                Component.onCompleted: everShow = true
            }
        }
    }
}