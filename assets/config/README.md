# 本地 MQTT 调试配置说明

本目录用于存放**仅本机使用、不提交到 git** 的 MQTT 运行时配置文件。

## 为什么需要它

通过 `flutter run` / `flutter build hap` 启动时可以传
`--dart-define-from-file=.local/dart_defines.dev.json` 注入开关与账号密码；
但在 **DevEco Studio 里直接点 Run** 运行 `app/ohos` 工程时，hvigor 调用
`flutter assemble` 不会带上 `DART_DEFINES`，导致 MQTT 开关与凭据丢失。
`MqttConfig` 在 debug 模式下会优先读取本目录的 `mqtt.local.json`，让
DevEco 直接运行也能正常连接 MQTT。

## 使用方式

1. 复制模板为 `mqtt.local.json`（该文件已在 `app/.gitignore` 中忽略，**不要提交**）：

   ```bash
   cd /Users/jimin/WorkBuddy/cai_hao_gou/app
   cp assets/config/mqtt.local.example.json assets/config/mqtt.local.json
   ```

2. 按本地 `backend/.env` 填写 `MQTT_USERNAME`、`MQTT_PASSWORD`、`MQTT_TOPIC_PREFIX`
   等字段（dev 服务器主题前缀为 `changhaogou-dev`）。

3. 重新运行 App，控制台应出现 `[MQTT] 已加载本地配置文件 ...` 并连接成功。

## 生效范围

- 仅 **debug** 模式读取该文件；release / profile 包只使用编译期
  `--dart-define` 参数，不会读取该文件。
- 文件缺失或格式错误时自动回退到 `--dart-define` 参数（默认关闭 MQTT）。
- 该文件会被 Flutter 打包进 debug 包，因此同样禁止写入正式环境凭据。

## 字段说明

| 字段 | 说明 | 默认值 |
| --- | --- | --- |
| `MQTT_ENABLED` | 是否启用 MQTT | `false` |
| `MQTT_HOST` | Broker 主机 | `ze0e6c91.ala.cn-shenzhen.emqxsl.cn` |
| `MQTT_PORT` | Broker 端口 | `8883` |
| `MQTT_TLS` | 是否使用 TLS | `true` |
| `MQTT_USERNAME` | 认证用户名 | 空 |
| `MQTT_PASSWORD` | 认证密码 | 空 |
| `MQTT_TOPIC_PREFIX` | 主题前缀 | `changhaogou-dev` |
| `MQTT_QOS` | 订阅 QoS（0/1/2） | `1` |
