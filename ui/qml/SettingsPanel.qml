import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15

// 设置面板（需求单 9.2；T-302 重构：全部控件带 objectName 供 selftest E11 合成点击验证）。
// 所有修改直接调用 petSettings 的 Q_INVOKABLE setter，C++ 侧持久化并发出
// settingsChanged -> PetEngine 同步皮肤/尺寸到模型 -> 视图即时刷新。
// QML 不保存任何业务状态，只做展示与转发。
ApplicationWindow {
    id: settingsPanel
    objectName: "settingsPanel"

    // petSettings / petEngine 来自 C++ context property（全局注入），此处不再声明

    width: 320
    height: 480
    title: "灵宠设置"
    color: "#FFFFFF"

    ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth

        ColumnLayout {
            width: parent.width
            anchors.margins: 16
            spacing: 10

            // ---- 外观 ----
            Text {
                Layout.fillWidth: true
                text: "外观"
                font.pixelSize: 14
                font.bold: true
                color: "#3B3F45"
            }

            Text {
                Layout.fillWidth: true
                text: "皮肤"
                font.pixelSize: 12
                color: "#8A9199"
            }
            Row {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 44
                spacing: 8
                Repeater {
                    // 供 selftest E11 经 itemAt(index) 取 delegate：Repeater 的 delegate 不在
                    // QObject 父子树上（由 QQmlContext 持有），findChild 遍历不到，只能经 Repeater 访问
                    objectName: "skinRepeater"
                    // 选中态绑定 petSettings.skin（Q_PROPERTY，设置变化时自动刷新）
                    model: ["orange", "grayblue", "pink"]
                    Rectangle {
                        width: 44; height: 44
                        radius: 8
                        color: modelData === "orange" ? "#EF9648"
                             : modelData === "grayblue" ? "#9AA7B5"
                             : "#EFA8BC"
                        border.color: petSettings && petSettings.skin === modelData ? "#3B3F45" : "transparent"
                        border.width: 2

                        Text {
                            anchors.centerIn: parent
                            text: modelData === "orange" ? "橘" : modelData === "grayblue" ? "灰" : "粉"
                            font.pixelSize: 12
                            font.bold: true
                            color: "#FFFFFF"
                        }
                        MouseArea {
                            // 静态 objectName 可靠（不含 modelData）；C++ 经 Repeater::itemAt(index)
                            // 拿到 delegate 后再用此名定位真正的点击接收者
                            objectName: "skinSwatchMouseArea"
                            anchors.fill: parent
                            onClicked: petSettings.setSkin(modelData)
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: "尺寸"
                font.pixelSize: 12
                color: "#8A9199"
            }
            Row {
                Layout.alignment: Qt.AlignHCenter
                spacing: 8
                Repeater {
                    // 供 selftest E11 经 itemAt(index) 取 delegate（delegate 不在 QObject 父子树上，
                    // findChild 遍历不到，只能经 Repeater 访问）
                    objectName: "sizeRepeater"
                    model: ["small", "medium", "large"]
                    Button {
                        text: modelData === "small" ? "小" : modelData === "medium" ? "中" : "大"
                        checkable: false
                        highlighted: petSettings && petSettings.petSize === modelData
                        onClicked: petSettings.setPetSize(modelData)
                    }
                }
            }

            // ---- 行为 ----
            Text {
                Layout.fillWidth: true
                text: "行为"
                font.pixelSize: 14
                font.bold: true
                color: "#3B3F45"
            }
            CheckBox {
                objectName: "toggleHideOnFullscreen"
                Layout.fillWidth: true
                text: "全屏应用时自动隐藏"
                checked: petSettings ? petSettings.hideOnFullscreen : true
                onToggled: petSettings.setHideOnFullscreen(checked)
            }
            CheckBox {
                objectName: "toggleTaskNotification"
                Layout.fillWidth: true
                text: "任务完成系统通知"
                checked: petSettings ? petSettings.taskNotification : false
                onToggled: petSettings.setTaskNotification(checked)
            }
            CheckBox {
                objectName: "toggleAutoStart"
                Layout.fillWidth: true
                text: "开机自启"
                checked: petSettings ? petSettings.autoStart : false
                onToggled: petSettings.setAutoStart(checked)
            }

            // ---- AI 对话接口（T-205 / T-209）----
            // 开箱即用：未配置时自动使用内置的免费默认通道；在下方填写自己的接口后即完全覆盖默认通道。
            // 密钥只存 Windows 凭据管理器（C++ 侧），此处输入框不回显已保存的密钥。
            Text {
                Layout.fillWidth: true
                text: "AI 对话接口"
                font.pixelSize: 14
                font.bold: true
                color: "#3B3F45"
            }
            // 如实告知当前实际生效的通道，避免"以为在用自己的接口、其实走的是默认通道"
            Text {
                objectName: "llmActiveChannelHint"
                Layout.fillWidth: true
                visible: conversation !== null
                text: conversation && conversation.usingDefault
                      ? "当前使用内置免费通道（开箱即用，无需配置）。对话内容会发送到第三方公共服务，且不保证服务稳定性；如需更稳定或更私密，请在下方填写自己的接口。"
                      : "当前使用你自己配置的接口。"
                color: conversation && conversation.usingDefault ? "#8A6D3B" : "#5A7F5A"
                font.pixelSize: 11
                wrapMode: TextEdit.Wrap
            }
            TextField {
                objectName: "llmBaseUrlField"
                Layout.fillWidth: true
                placeholderText: "接口地址，如 https://ark.cn-beijing.volces.com/api/plan/v3"
                text: conversation ? conversation.apiBaseUrl : ""
                onEditingFinished: if (conversation) conversation.saveApiConfig(text, llmModelField.text, "")
            }
            TextField {
                objectName: "llmModelField"
                Layout.fillWidth: true
                placeholderText: "模型名称，如 glm-5.3-flash"
                text: conversation ? conversation.apiModel : ""
                onEditingFinished: if (conversation) conversation.saveApiConfig(llmBaseUrlField.text, text, "")
            }
            TextField {
                objectName: "llmApiKeyField"
                Layout.fillWidth: true
                placeholderText: conversation && conversation.apiKeySet ? "密钥已保存（留空保持不变）" : "API Key"
                echoMode: TextInput.Password
                onEditingFinished: if (conversation && text.length > 0) {
                    conversation.saveApiConfig(llmBaseUrlField.text, llmModelField.text, text)
                    text = ""
                }
            }
            // 一键回到默认通道：清空自定义配置与密钥，重新落到内置免费通道
            Button {
                objectName: "llmUseDefaultButton"
                text: "恢复内置免费通道"
                visible: conversation !== null && (conversation.apiBaseUrl.length > 0 || conversation.apiKeySet)
                onClicked: if (conversation) {
                    conversation.clearApiKey()
                    conversation.saveApiConfig("", "", "")
                    llmBaseUrlField.text = ""
                    llmModelField.text = ""
                }
            }

            // ---- 备用通道（主 key 额度用尽时自动切换；直接计费）----
            Text {
                Layout.fillWidth: true
                Layout.topMargin: 8
                text: "备用通道（额度用尽时自动切换，按量计费）"
                font.pixelSize: 13
                font.bold: true
                color: "#3B3F45"
            }
            TextField {
                objectName: "llmFallbackBaseUrlField"
                Layout.fillWidth: true
                placeholderText: "备用接口地址，如 https://ark.cn-beijing.volces.com/api/v3"
                text: conversation ? conversation.fallbackBaseUrl : ""
                onEditingFinished: if (conversation) conversation.saveFallbackConfig(text, llmFallbackModelField.text, "")
            }
            TextField {
                objectName: "llmFallbackModelField"
                Layout.fillWidth: true
                placeholderText: "备用模型名称（以服务商提供的接入点为准）"
                text: conversation ? conversation.fallbackModel : ""
                onEditingFinished: if (conversation) conversation.saveFallbackConfig(llmFallbackBaseUrlField.text, text, "")
            }
            TextField {
                objectName: "llmFallbackKeyField"
                Layout.fillWidth: true
                placeholderText: "备用 API Key（留空保持不变）"
                echoMode: TextInput.Password
                onEditingFinished: if (conversation && text.length > 0) {
                    conversation.saveFallbackConfig(llmFallbackBaseUrlField.text, llmFallbackModelField.text, text)
                    text = ""
                }
            }

            Item { Layout.preferredHeight: 8 }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 8
                Button {
                    objectName: "buttonResetAll"
                    text: "恢复默认"
                    onClicked: petSettings.resetAll()
                }
                Button {
                    objectName: "buttonClose"
                    text: "关闭"
                    onClicked: settingsPanel.close()
                }
            }
        }
    }
}
