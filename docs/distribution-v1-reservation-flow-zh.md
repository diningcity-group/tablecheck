# TableCheck Distribution v1 餐厅预订流程总结

## 文档范围

本文根据 TableCheck 官方文档 `Distribution v1` 的实现流程整理，面向“在自有网站/应用里原生下单预订餐厅”的场景。

- Distribution v1 文档：
  `https://tablecheck.atlassian.net/wiki/spaces/API/pages/4637950094/Distribution+v1`
- Webhook 文档：
  `https://tablecheck.atlassian.net/wiki/spaces/API/pages/44631150/Sync+v1`

说明：

- 本文只总结“餐厅预订流程”及对应接口。
- 参数定义和 `required` 标记以 `https://api.tablecheck.com/api/distribution/v1/docs` 返回的 OpenAPI 文档为准。
- 如果实现流程说明和 OpenAPI `required` 存在差异，本文会把两者分开写清楚。
- 更完整字段、枚举值、筛选条件请以 API Console 为准。

## 基本结论

Distribution v1 的预订闭环可以概括为：

1. 预先同步餐厅基础数据。
2. 搜索符合时间/人数条件的餐厅。
3. 查看某家餐厅可订日期和可订时段。
4. 在用户确认页创建 `Blockage` 锁位。
5. 用 `Blockage` 创建正式 `Reservation`。
6. 后续如需改期、改人数、取消，分别调用更新或取消接口。
7. 如需接收预订变更，再配置 webhook setting。

## 接口基址

Distribution v1：

```text
https://api.tablecheck.com/api/distribution/v1/...
```

Webhook setting endpoint：

```text
https://api.tablecheck.com/api/sync/v1/...
```

## 预订流程总表

| 步骤 | 目的 | 接口 | 必须参数 | 说明 |
| --- | --- | --- | --- | --- |
| 1 | 预缓存餐厅基础资料 | `GET /shops` | OpenAPI 无必填参数 | 文档建议先预缓存 shop 与 cuisine 数据；正文只展开了 `/shops`，`cuisine` 端点在该页未写出具体路径。 |
| 2 | 按时间/人数搜索可订餐厅 | `GET /shops` | OpenAPI 无必填参数 | 按可订性搜索时，推荐同时传 `datetime` 和 `pax`。 |
| 3 | 查询某餐厅哪些日期可订 | `GET /calendar/{shop_id}` | 路径：`shop_id` | OpenAPI 中其余查询参数都不是必填。 |
| 4 | 查询某餐厅哪些时段可订 | `GET /timetable/{shop_id}` | 路径：`shop_id` | OpenAPI 中其余查询参数都不是必填。 |
| 5 | 创建锁位 `Blockage` | `POST /blockages` | `shop_id`、`start_at`、`pax` | 推荐在用户进入“确认页”时创建。默认 5 分钟过期。 |
| 6 | 续期或修改 `Blockage` | `PUT /blockages/{blockage_id}` | 路径：`blockage_id`；OpenAPI 要求 request body 存在，但 body 内字段都不是必填 | 可以只续期，也可以改时间/人数/偏好。 |
| 7 | 创建正式预订 `Reservation` | `POST /reservations` | OpenAPI 必填：`shop_id`、`pax`、`start_at`、`last_name` | 流程上通常还应传 `blockage_id`，虽然它没有被 OpenAPI 标成 required。 |
| 8 | 修改已有预订 | `PUT /reservations/{reservation_id}` | 路径：`reservation_id`；OpenAPI 要求 request body 存在，但 body 内字段都不是必填 | 若改时间或人数，通常需要先重新创建 `blockage`。 |
| 9 | 取消预订 | `PUT /reservations/{reservation_id}/cancel` | 路径：`reservation_id` | request body 整体可省略。 |
| 10 | 查询预订列表 | `GET /reservations` | OpenAPI 无必填参数 | 可按 `start_at`、`created_at`、`updated_at`、`shop_ids` 等过滤。 |
| 11 | 配置 webhook setting | `PUT /webhooks` | `callback_url` 是核心配置项 | 本项目范围是 webhook setting，不展开通用 Sync v1 轮询能力。 |

## 分步骤说明

### 1. 预缓存餐厅资料

文档建议先把餐厅基础资料缓存下来，包括名称、描述、图片等。这样做的目的，是让前台搜索和展示不必每次都临时拼装基础信息。

接口：

```text
GET /shops?page=0
```

补充：

- 页面正文明确提到要预缓存 `shop` 和 `cuisine`。
- 但在该页里只有 `/shops` 给出了具体说明和示例。

### 2. 搜索某个时间点可订的餐厅

当用户给出就餐时间和人数后，先在全量餐厅里筛出“有机会可订”的候选结果。

接口：

```text
GET /shops?datetime=2018-01-25T18:00:00Z&pax=3
```

OpenAPI 必填参数：

- 无

按“搜索可订性”使用时的推荐参数：

- `datetime`：希望围绕哪个具体时间点搜索可订性，格式为 `date-time`
- `pax`：希望预订的人数

其余可选参数：

- `ids`：按指定 shop id 列表过滤
- `slugs`：按指定 shop slug 列表过滤
- `geo_latitude`：距离搜索的中心点纬度
- `geo_longitude`：距离搜索的中心点经度
- `geo_distance`：距离搜索半径，单位米
- `seat_types`：按座位类型过滤，如 `open`、`counter`、`private`
- `smoking`：按吸烟偏好过滤，可选 `smoking` 或 `non_smoking`
- `mini`：若为 `true`，只返回可订性，不返回完整店铺信息
- `page`：分页页码，从 0 开始
- `per_page`：每页返回数量
- `search_after`：基于游标继续翻页
- `sort_by`：排序字段，如 `distance`、`slug`、`name`
- `sort_order`：排序方向，`asc` 或 `desc`
- `name`：按店名过滤
- `cuisines`：按菜系 key 过滤
- `tags`：按标签 key 过滤
- `service_modes`：按服务模式过滤，如 `dining`、`pickup`
- `budget_lunch_min`：午市预算下限
- `budget_lunch_max`：午市预算上限
- `budget_dinner_min`：晚市预算下限
- `budget_dinner_max`：晚市预算上限
- `address_city`：按城市、区、行政区名称过滤
- `address_region`：按州、省、区域过滤
- `address_postal_code`：按邮编过滤
- `address_country`：按国家过滤
- `include_fields`：白名单，只返回指定字段
- `exclude_fields`：黑名单，排除指定字段

适用场景：

- 用户先选“时间 + 人数”，系统返回多个可订餐厅候选。

### 3. 查看某家餐厅哪些日期可订

用户选中某家餐厅后，通常会先看“哪些日期还有位”。

接口：

```text
GET /calendar/{shop_id}?date_min=2018-01-25&date_max=2018-02-10&time=18:00&pax=3
```

OpenAPI 必填参数：

- 路径参数：`shop_id`

其余查询参数全部可选：

- `pax`：希望预订的人数
- `datetime`：围绕某个完整时间点查可订日期
- `datetime_min`：完整时间范围查询的开始时间
- `datetime_max`：完整时间范围查询的结束时间
- `date`：希望查询的某一天
- `date_min`：日期范围开始
- `date_max`：日期范围结束
- `time`：希望就餐的时段，例如 `18:00`
- `time_min`：时间范围开始，例如 `15:00`
- `time_max`：时间范围结束，例如 `20:00`
- `seat_types`：希望的座位类型
- `smoking`：吸烟偏好
- `service_category_id`：指定某个 service category
- `include_fields`：白名单，只返回指定字段
- `exclude_fields`：黑名单，排除指定字段

补充：

- 在实现流程说明里，这一步通常会带 `party size` 和 `desired seating time`。
- 返回的是指定日期区间内“哪些日期可订”。
- 查询范围限制在当前时间起 3 个自然月内。

### 4. 查看某家餐厅哪些时段可订

如果前端需要给用户展示具体时段列表，而不是只看某天能不能订，就用 `timetable`。

接口：

```text
GET /timetable/{shop_id}?date_min=2018-01-25&date_max=2018-02-10&time=18:00&pax=3
```

OpenAPI 必填参数：

- 路径参数：`shop_id`

其余查询参数全部可选：

- `pax`：希望预订的人数
- `datetime`：围绕某个完整时间点查可订时段
- `datetime_min`：完整时间范围查询的开始时间
- `datetime_max`：完整时间范围查询的结束时间
- `date`：希望查询的某一天
- `date_min`：日期范围开始
- `date_max`：日期范围结束
- `time`：希望就餐的时段，例如 `18:00`
- `time_min`：时间范围开始
- `time_max`：时间范围结束
- `seat_types`：希望的座位类型
- `smoking`：吸烟偏好
- `service_category_id`：指定某个 service category
- `include_fields`：白名单，只返回指定字段
- `exclude_fields`：黑名单，排除指定字段

补充：

- 返回的是更细粒度的可订时段。
- 单次查询最多覆盖 7 天。

### 5. 创建 `Blockage` 锁位

在用户已经选定餐厅、日期、时间、人数，并进入最终确认页时，官方建议先创建 `Blockage`。它的作用是临时锁住桌位，避免用户结账/确认过程中席位被别人抢走。

接口：

```text
POST /blockages
```

请求体示例：

```json
{
  "shop_id": "chez-vesper",
  "start_at": "2020-02-12T19:00:00+0900",
  "pax": 2
}
```

OpenAPI 必填参数：

- `shop_id`：要创建 blockage 的店铺 ID
- `start_at`：顾客希望到店的时间
- `pax`：本次锁位对应的人数

可选参数：

- `reservation_id`：仅在“修改已有 reservation 的场景”下使用，用于关联这次锁位
- `expires_at`：blockage 的具体过期时间
- `expiry_ttl`：blockage 的有效秒数；如果同时传了 `expires_at`，通常会以 `expires_at` 为准
- `seat_types`：希望锁定的座位类型
- `smoking`：顾客的吸烟偏好
- `service_category_id`：希望锁定的 service category

补充：

- 默认有效期为 5 分钟。
- 如果用户停留较久，可以通过更新 `Blockage` 来续期。

### 6. 续期或修改 `Blockage`

如果用户在确认页停留太久，或又改了时间/人数，可以更新已有 `Blockage`。

接口：

```text
PUT /blockages/{blockage_id}
```

请求体示例：

```json
{
  "start_at": "2020-02-12T19:30:00+0900",
  "pax": 3
}
```

OpenAPI 必填参数：

- 路径参数：`blockage_id`

OpenAPI 要求 request body 存在，但 body 内字段都不是必填。可选字段如下：

- `start_at`：新的到店时间；不传则保持不变
- `expires_at`：新的过期时间
- `expiry_ttl`：新的有效秒数
- `pax`：新的人数；不传则保持不变
- `seat_types`：新的座位类型偏好
- `smoking`：新的吸烟偏好
- `service_category_id`：新的 service category

补充：

- 文档明确说明它可以把有效期再续 5 分钟。
- 但正文没有明确写出“仅续期时是否允许空 body”，因此实现时应以 API Console 为准。

### 7. 创建正式预订 `Reservation`

用户点击确认后，用 `Blockage` 创建正式预订。

接口：

```text
POST /reservations
```

OpenAPI 请求体示例：

```json
{
  "shop_id": "chez-vesper",
  "blockage_id": "5e4014ae801a0a5efc000137",
  "start_at": "2020-02-12T19:30:00+0900",
  "pax": 3,
  "last_name": "Yamada"
}
```

OpenAPI 必填参数：

- `shop_id`：reservation 所属店铺 ID
- `pax`：预订总人数；必须和所用 blockage 的人数一致
- `start_at`：到店时间；必须和所用 blockage 的时间一致
- `last_name`：顾客姓氏；OpenAPI 明确列为必填

OpenAPI 可选参数：

- `blockage_id`：通过 `/blockages` 创建出来、且尚未过期的 blockage ID；成功创建/更新 reservation 后，这个 blockage 会被消费掉
- `special_request`：顾客的自由文本备注，如忌口、特殊要求
- `purpose`：订位用途，如生日、商务、家庭聚餐
- `seat_types`：希望的座位类型
- `smoking`：顾客的吸烟偏好
- `ref`：你自己系统里的 reservation 标识
- `pax_adult`：成人数量
- `pax_senior`：长者数量
- `pax_child`：儿童数量
- `pax_baby`：婴儿数量
- `reservation_flag_ids`：要挂到这笔 reservation 上的 flag id 列表
- `customer_id`：TableCheck 里的 customer id
- `customer_ref`：你自己系统里的 customer 标识
- `first_name`：顾客名字
- `alt_first_name`：顾客名字的另一种写法，例如中文
- `alt_last_name`：顾客姓氏的另一种写法，例如中文
- `name_recording_url`：顾客姓名的录音地址，需公网可访问
- `locale`：顾客接收消息时的语言，不等同于全局 `config.locale`
- `email`：顾客邮箱
- `phone`：顾客联系电话
- `sms_number`：用于接收短信通知的手机号
- `party_name`：团体/聚会名称
- `room_name`：酒店房号
- `service_category_id`：希望分配到的 service category
- `orders`：随 reservation 一起下的预点菜项目

补充：

- 按实现流程，创建 Reservation 时通常还应传 `blockage_id`，虽然它没有被 OpenAPI 标成 required。
- 文档特别说明：即使 `Blockage` 失效，接口仍“可能尝试创建预订”，但成功与否不保证。
- 实际实现里不要依赖这个宽松行为，应该在 `Blockage` 仍有效时完成确认。

### 8. 修改已有预订

当用户要改时间、人数或其他允许修改的字段时，调用更新接口。

接口：

```text
PUT /reservations/{reservation_id}
```

请求体示例：

```json
{
  "blockage_id": "5e4014ae801a0a5efc000137",
  "start_at": "2020-02-12T19:30:00+0900",
  "pax": 3
}
```

OpenAPI 必填参数：

- 路径参数：`reservation_id`

OpenAPI 要求 request body 存在，但 body 内字段都不是必填。可选字段如下：

- `blockage_id`：新的 blockage ID；改时间或改人数时通常要传这个
- `special_request`：新的顾客备注
- `purpose`：新的订位用途
- `seat_types`：新的座位类型偏好
- `smoking`：新的吸烟偏好
- `ref`：你自己系统里的 reservation 标识
- `pax_adult`：成人数量
- `pax_senior`：长者数量
- `pax_child`：儿童数量
- `pax_baby`：婴儿数量
- `reservation_flag_ids`：reservation flag 列表
- `pax`：新的总人数；必须和新的 blockage 人数一致
- `start_at`：新的到店时间；必须和新的 blockage 时间一致
- `orders`：新的预点菜项目列表

如果改的是时间或人数，流程说明明确要求：

1. 先重新创建一个 `Blockage`
2. 再把新的 `blockage_id` 传给更新接口

补充：

- 文档说明“只有部分字段可以被修改”，并不是整张预订单都能随便改。

### 9. 取消预订

接口：

```text
PUT /reservations/{reservation_id}/cancel
```

请求体示例：

```json
{
  "cancel_reason_type": "mistake",
  "cancel_reason": "Cancelled due to weather"
}
```

OpenAPI 必填参数：

- 路径参数：`reservation_id`

OpenAPI request body 整体可省略；若传 body，可选字段为：

- `cancel_reason_type`：结构化取消原因，如 `mistake`、`travel`、`other`
- `cancel_reason`：自由文本取消原因
- `cancel_policy_html`：餐厅取消政策的 HTML 文本

取消限制：

- 已经过去的预订不能取消
- 已处于 `seated` 状态的预订不能取消

典型错误码：

```json
{
  "error": {
    "code": "reservation_cannot_be_cancelled_by_user",
    "message": "Reservation cancellation failed: reservation is in the past"
  }
}
```

### 10. 查询预订列表

如果你的系统需要后台对账、订单管理，或者要把 TableCheck 的预订数据同步进自己的管理后台，就需要用列表接口拉取预订。

接口：

```text
GET /reservations?start_at_min=2020-01-01T0:00:00Z&start_at_max=2020-01-02T0:00:00Z&page=3
```

OpenAPI 查询参数全部可选：

- `ids`：按 reservation id 列表过滤
- `shop_ids`：按店铺 id 列表过滤
- `created_at_min`：按创建时间下限过滤
- `created_at_max`：按创建时间上限过滤
- `updated_at_min`：按更新时间下限过滤
- `updated_at_max`：按更新时间上限过滤
- `start_at_min`：按到店时间下限过滤
- `start_at_max`：按到店时间上限过滤
- `page`：分页页码，从 0 开始
- `per_page`：每页数量
- `sort`：排序字段，可选 `created_at`、`updated_at`、`start_at`
- `sort_order`：排序方向，`asc` 或 `desc`
- `customer_ids`：按 customer id 列表过滤
- `service_category_ids`：按 service category id 列表过滤

说明：

- 页面正文说该接口支持“various query parameters”。
- 页面示例展示的是“查询某一天的全部预订并分页返回”。
- 更完整筛选项仍需以 API Console 为准。

### 11. 配置 Webhook Setting

本项目范围内，和 webhook 相关的重点是“配置 webhook setting”，而不是展开整个 Sync v1 能力面。

接口：

```text
PUT /webhooks
```

核心参数：

- 配置 `callback URL`

适用场景：

- 希望 TableCheck 主动把变更推送到你的系统。

补充：

- 如果使用 webhook，回调成功需要返回 HTTP 2xx。
- webhook 超时为 10 秒，失败会再重试 2 次，总计 3 次投递。

## 实际落地时的推荐顺序

如果你的目标是完成一个最小可用预订流程，推荐按下面顺序实现：

1. `GET /shops`
2. `GET /calendar/{shop_id}` 或 `GET /timetable/{shop_id}`
3. `POST /blockages`
4. `POST /reservations`
5. `PUT /reservations/{reservation_id}`
6. `PUT /reservations/{reservation_id}/cancel`
7. `PUT /webhooks`

## 一句话总结

TableCheck Distribution v1 的核心思路不是“直接下预订”，而是“先查可订性，再创建 `Blockage` 锁位，最后带着 `blockage_id` 创建正式 `Reservation`”；后续变更和取消各走独立接口，webhook 相关则聚焦在 setting 配置。

## IRB / `bin/console` 整体流程示例

下面这段代码适合直接放进 `irb` 或 `bin/console` 里顺序执行，用来跑一遍“查店铺 -> 查可订性 -> 创建 blockage -> 创建 reservation -> 查 reservation 列表 -> 可选取消”的完整流程。

说明：

- 先把 `api_key` 和 `shop_id` 换成你的测试值。
- 时间一定要按门店本地时区构造；不要随手硬编码 `+09:00`。
- 你当前文档里这家 `shop01` 的 `time_zone` 实测是 `Asia/Hong_Kong`，也就是 `UTC+08:00`。
- “修改 reservation” 这一步依赖你重新找到一个可订时段并重新创建 blockage，所以我放成可选代码。

```ruby
require "time"
require "date"
require "pp"
require_relative "lib/tablecheck"

api_key = "xxx"
shop_id = "shop01"

Tablecheck.configure do |config|
  config.api_key = api_key
  config.locale = "en"
end

client = Tablecheck.client

# 1. 先看店铺是否能查到
shops = client.list_shops(page: 0, per_page: 10)
puts "shops count: #{shops.fetch('shops', []).size}"
pp shops

shop = client.list_shops(slugs: shop_id).fetch("shops").first
puts "shop timezone=#{shop.fetch('time_zone')}"

# 2. 设定一个未来时间，避免测试时段已经过去
# shop01 实测是 Asia/Hong_Kong，所以这里用 +08:00。
# 如果你换了别的店，记得改成那个店自己的本地时区。
target_date = Date.today + 7
target_time = Time.parse("#{target_date} 19:00:00 +08:00")
target_time_str = target_time.iso8601
target_date_str = target_date.iso8601

puts "target_time=#{target_time_str}"

# 3. 搜索该时间点、该人数下有哪些店可订
shop_search = client.list_shops(
  datetime: target_time_str,
  pax: 2
)
puts "availability search ok"
pp shop_search

# 4. 看指定店铺在这个日期附近哪些日期可订
calendar = client.list_calendar(
  shop_id: shop_id,
  date_min: target_date_str,
  date_max: (target_date + 2).iso8601,
  time: "19:00",
  pax: 2
)
puts "calendar ok"
pp calendar

# 5. 看指定店铺更细的可订时段
timetable = client.list_timetable(
  shop_id: shop_id,
  date_min: target_date_str,
  date_max: target_date_str,
  time: "18:00",
  pax: 21
)
puts "timetable ok"
pp timetable

# 6. 创建 blockage 锁位
blockage = client.create_blockage(
  shop_id: shop_id,
  start_at: target_time,
  pax: 2
)
blockage_id = blockage.fetch("blockage").fetch("id")
puts "blockage created: #{blockage_id}"
pp blockage

# 7. 如有需要，可以续期或微调 blockage
renewed_blockage = client.update_blockage(
  blockage_id: blockage_id,
  start_at: target_time,
  pax: 2
)
puts "blockage renewed"
pp renewed_blockage

# 8. 创建正式 reservation
reservation = client.create_reservation(
  shop_id: shop_id,
  # blockage_id: blockage_id,
  start_at: target_time,
  pax: 11,
  last_name: "User",
  first_name: "Test",
  email: "test.user@example.com",
  phone: "+818011112222"
)
reservation_id = reservation.fetch("reservation").fetch("id")
puts "reservation created: #{reservation_id}"
pp reservation

# 9. 查该时间范围内的 reservation 列表
reservations = client.list_reservations(
  start_at_min: (target_time - 24 * 60 * 60).utc.iso8601,
  start_at_max: (target_time + 24 * 60 * 60).utc.iso8601,
  page: 0,
  per_page: 10
)
puts "reservations count: #{reservations.fetch('reservations', []).size}"
puts "reservations list ok"
pp reservations

# 10. 可选：修改 reservation
# 如果要改时间或人数，必须先重新创建一个新的 blockage
#
# new_time = target_time + 30 * 60
# new_blockage = client.create_blockage(
#   shop_id: shop_id,
#   start_at: new_time,
#   pax: 2
# )
# updated_reservation = client.update_reservation(
#   reservation_id: reservation_id,
#   blockage_id: new_blockage.fetch("blockage").fetch("id"),
#   start_at: new_time,
#   pax: 2
# )
# puts "reservation updated"
# pp updated_reservation

# 11. 可选：取消 reservation
# 如果你只是想完整验证一遍生命周期，可以把下面这段打开
#
# cancelled_reservation = client.cancel_reservation(
#   reservation_id: reservation_id,
#   cancel_reason_type: "mistake",
#   cancel_reason: "cancelled by integration test"
# )
# puts "reservation cancelled"
# pp cancelled_reservation

# 12. 可选：配置 webhook
# webhook_result = client.set_webhook(
#   callback_url: "https://your-app.example.com/tablecheck/webhook",
#   shop_ids: [shop_id]
# )
# puts "webhook configured"
# pp webhook_result

```
