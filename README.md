# Tablecheck Ruby Gem

A Ruby interface for the TableCheck API focused on native booking operations and webhook settings.

This gem is primarily intended to:

- create, update, and cancel reservations via Distribution v1
- configure webhook settings via the webhook endpoint

## Installation

Add this line to your application's Gemfile:

```ruby
gem 'tablecheck'
```

And then execute:

    $ bundle install

Or install it yourself as:

    $ gem install tablecheck

## Configuration

Before using the client, you need to configure the gem with your API key. This is typically done in an initializer file (e.g., `config/initializers/tablecheck.rb` in a Rails app).

```ruby
Tablecheck.configure do |config|
  config.api_key = "API_KEY"

  # The default endpoints can also be overridden if necessary:
  # config.booking_endpoint = "https://api.tablecheck.com/api/distribution/v1"
  # config.sync_endpoint = "https://api.tablecheck.com/api/sync/v1"

  # Set the `Accept-Language` header for all requests (defaults to "en").
  # Whether a given field actually comes back localized depends on the API field:
  # some fields return translation maps, and some plain fields may not change.
  config.locale = "en"

  # Logger used for request/response logging (defaults to `Logger.new($stdout)`).
  # Set to `nil` to disable logging, or pass any object responding to
  # `info`, `debug` and `error` (e.g. `Rails.logger`).
  config.logger = Rails.logger
end
```

## Usage

After configuring the gem, use `Tablecheck.client` to build a client from the current global configuration.

```ruby
client = Tablecheck.client
```

You can also initialize a client with a specific API key, which will override the global configuration for that instance:

```ruby
client = Tablecheck::Client.new(api_key: "ANOTHER_API_KEY")
```

### Automatic Time and Date Formatting

A key feature of this gem is the automatic conversion of Ruby's time and date objects. You can pass `Time`, `DateTime`, and `Date` objects directly as parameters. The gem will automatically format them into the ISO 8601 strings required by the TableCheck API.

- `Time` and `DateTime` objects are converted to UTC time strings (e.g., `"2026-01-01T10:00:00Z"`).
- `Date` objects are converted to date strings (e.g., `"2026-01-01"`).

This allows you to work with time objects naturally in your application without worrying about manual formatting.

Important: create your `Time` values in the shop's local timezone. For example, a Hong Kong shop should usually use `+08:00`, not `+09:00`.

```ruby
Time.new(2026, 6, 25, 19, 30, 0, "+08:00")
```

### Distribution API

Available methods in this gem:

- `list_shops`
- `list_calendar`
- `list_timetable`
- `create_blockage`
- `update_blockage`
- `list_reservations`
- `create_reservation`
- `update_reservation`
- `cancel_reservation`

#### List Shops

Fetch shops. When you pass `datetime` and `pax`, the API filters by availability around that time.

```ruby
shops = client.list_shops(
    page: 0,
    per_page: 10,
)

pp shops["shops"]
```

Response shape:

```ruby
{
  "shops" => [
    { "id" => "683fd9185d49ac08af67b0cc", "slug" => "shop01" }
  ],
  "pagination" => { "page" => 0, "per_page" => 20 }
}
```

#### Check Availability Calendar

Fetch which dates are available for a specific shop.

```ruby
calendar = client.list_calendar(
  shop_id: "shop01",
  date_min: Date.new(2026, 6, 25),
  date_max: Date.new(2026, 6, 27),
  time: "19:00",
  pax: 2
)

pp calendar["calendar"]["availability"]
```

Response shape:

```ruby
{
  "calendar" => {
    "id" => "...",
    "slug" => "...",
    "availability" => ["2026-06-25", "2026-06-26"]
  }
}
```

#### Check Availability Timetable

Fetch which exact timeslots are available for a specific shop.

```ruby
timetable = client.list_timetable(
  shop_id: "shop01",
  date_min: Date.new(2026, 6, 25),
  date_max: Date.new(2026, 6, 25),
  time: "19:00",
  pax: 2
)

pp timetable["timetable"]["availability"]
```

The availability values are returned in UTC, for example `"2026-06-25T11:00:00.000Z"`. Convert them to the shop's local timezone before displaying them:

```ruby
local_slots = timetable["timetable"]["availability"].map do |slot|
  Time.parse(slot).getlocal("+08:00")
end

pp local_slots
```

Important:

- if a timeslot is present in `availability`, it means the shop can still accept a booking for the `pax` you queried
- it does not mean the timeslot has no bookings yet
- `max_pax` on a shop is not "remaining capacity for this slot"; it is the shop's configured upper bound for a single booking

#### Reservation Workflow

The recommended workflow for creating or modifying a reservation involves first creating a `Blockage`. This temporarily holds the table to prevent double bookings while the user finalizes their details.

1.  **Create a Blockage**: Lock a table for a specific time and party size.
2.  **Create/Update Reservation**: Use the `id` from the blockage response to finalize the reservation.

#### 1. Create a Blockage

Locks a table for 5 minutes.

```ruby
blockage_params = {
  shop_id: "shop01",
  pax: 2,
  start_at: Time.new(2026, 6, 25, 19, 30, 0, "+08:00")
}
blockage_response = client.create_blockage(**blockage_params)
blockage_id = blockage_response["blockage"]["id"]
# => "5e4014ae801a0a5efc000137"
```

You can also update a blockage to extend its 5-minute lifetime or change its details:
```ruby
client.update_blockage(
  blockage_id: blockage_id,
  pax: 3,
  start_at: Time.new(2026, 6, 25, 20, 00, 0, "+08:00")
)
```

#### 2. Create a Reservation

Create a new reservation using the `blockage_id`. According to the current OpenAPI schema, `shop_id`, `pax`, `start_at`, and `last_name` are required. In practice you will usually also send `blockage_id`.

```ruby
reservation_params = {
  shop_id: "shop01",
  blockage_id: blockage_id,
  pax: 2,
  start_at: Time.new(2026, 12, 25, 19, 30, 0, "+08:00"),
  last_name: "Doe",
  first_name: "John",
  email: "john.doe@example.com",
  phone: "+818011112222",
  # ... other reservation parameters
}
reservation_response = client.create_reservation(**reservation_params)
reservation_id = reservation_response["reservation"]["id"]
puts reservation_id
```

Response shape:

```ruby
{
  "reservation" => {
    "id" => "...",
    "shop_id" => "...",
    "start_at" => "...",
    "pax" => 2
  }
}
```

#### Update a Reservation

To update an existing reservation. If changing time or party size, you must create a new blockage first.

```ruby
update_params = {
  reservation_id: "some_reservation_id",
  blockage_id: "new_blockage_id_if_required",
  pax: 3,
  start_at: Time.new(2026, 12, 25, 20, 0, 0, "+08:00")
}
response = client.update_reservation(**update_params)
puts response["reservation"]["id"]
```

#### Cancel a Reservation

To cancel an existing reservation. This does not require a blockage.

```ruby
cancel_params = {
  reservation_id: "some_reservation_id",
  cancel_reason_type: "mistake"
}
response = client.cancel_reservation(**cancel_params)
puts response["reservation"]["status"]
```

#### List Reservations

Fetch a list of reservations. You can filter the results by passing query parameters.

```ruby
filter_params = {
  start_at_min: Time.new(2026, 1, 1, 0, 0, 0, "+08:00"),
  start_at_max: Time.new(2026, 1, 2, 0, 0, 0, "+08:00"),
  page: 1
}
reservations = client.list_reservations(**filter_params)
puts reservations["reservations"]
```

Useful query params include:

- `ids`
- `shop_ids`
- `created_at_min`
- `created_at_max`
- `updated_at_min`
- `updated_at_max`
- `start_at_min`
- `start_at_max`
- `page`
- `per_page`
- `sort`
- `sort_order`
- `customer_ids`
- `service_category_ids`

### Web Booking v1 Note

Web Booking v1 should be used when diners are redirected to TableCheck booking pages. This gem's create/update/cancel flow is implemented against Distribution v1 endpoints.

### Webhook Settings

TableCheck exposes webhook configuration through the webhook endpoint. This gem supports setting and updating that webhook configuration.

**How it Works:**

1.  You use the `set_webhook` method to register a `callback_url` with TableCheck. You can scope the notifications to specific shops using the `shop_ids` parameter.
2.  When an event occurs for a scoped shop, TableCheck sends a `POST` request to your `callback_url`.
3.  The body of this `POST` request is a `SyncEvent` object (as a JSON payload). This object tells you *what* happened (e.g., `event_type: "created"`) and to *which object* (`syncable_type: "booking"`, `syncable_id: "some_booking_id"`).
4.  Your application is then responsible for using this information, for example, by making another API call to fetch the full details of the updated object.

Webhook delivery behavior documented by TableCheck: callback timeout is 10 seconds, and failed callbacks are retried twice (3 attempts total).

Our gem helps with Step 1. Handling the incoming webhook (Steps 2-4) is done in your application (e.g., in a Rails controller).

#### Set or Update a Webhook

Use the `set_webhook` method to set or change your webhook configuration. This single method handles both creation and updates, as it corresponds to the `PUT /webhooks` endpoint which replaces the entire configuration.

You can specify whether TableCheck should send notifications via `POST` or `PUT` using the `callback_method` parameter. It defaults to `"post"`.

The following example sets up a webhook that uses HTTP Authorization for security. TableCheck will include the `callback_password` value in the `Authorization` header of every webhook it sends.

```ruby
webhook_params = {
  callback_url: "https://your-app.com/webhooks/tablecheck",
  shop_ids: ["shop01"],
  callback_auth_method: "http",
  callback_password: "a-very-secret-token-to-verify-the-request" # This will be sent in the Authorization header
}
# This will configure webhooks to be sent via POST (the default)
response = client.set_webhook(**webhook_params)
puts response

# To have webhooks sent via PUT instead:
response = client.set_webhook(callback_method: "put", **webhook_params)
puts response
```

**Example `SyncEvent` payload received at your `callback_url`:**
```json
{
  "id": "ae5355ca1fd337ed5d6893e2",
  "event_type": "created",
  "syncable_type": "customer",
  "syncable_id": "ca1fd893e2fae5355337ed5d6",
  "syncable_ref": "your_id_here",
  "franchise_id": "344e1e5a1fd897ed5d635533c",
  "shop_id": "893e1fd5355362f37ed5daeca",
  "created_at": "2021-08-12T03:06:10.852Z"
}
```

### Error Handling

When the TableCheck API returns an error (any non-2xx HTTP status), the client will raise a `Tablecheck::APIError` exception. This exception contains the error code and message returned by the API.

You can rescue this exception to handle API errors gracefully:

```ruby
begin
  client = Tablecheck.client
  # This request is missing required parameters and will fail
  client.create_blockage(shop_id: "shop01")
rescue Tablecheck::APIError => e
  puts "API Error Caught!"
  puts "Code: #{e.code}"       # => e.g., "invalid_parameter"
  puts "Message: #{e.message}" # => e.g., "pax is missing"
end
```

### Logging

The gem logs every API call so you can trace what was sent to TableCheck and what came back. By default it writes to `$stdout` via the standard library `Logger`.

Each request produces:

- an **operation** line, e.g. `Tablecheck Creating blockage (shop_id: shop01 pax: 2 ...)`
- a **request** line at `info` level, e.g. `Tablecheck --> POST https://api.tablecheck.com/api/distribution/v1/blockages`
- **request headers/body** at `debug` level
- a **response** line at `info` (or `error` for non-2xx) with status and elapsed time, e.g. `Tablecheck <-- 200 POST ... (342ms)`
- **response headers/body** at `debug` level (bodies over 2,000 characters are truncated)

Sensitive data is never written to the log: the `Authorization` header (your API key) and `callback_password` in webhook payloads are replaced with `[REDACTED]`.

At the default `Logger::INFO` level you only see the operation, request and response summary lines. Set `config.logger.level = Logger::DEBUG` to also see full request/response headers and bodies (note that response bodies may contain customer PII such as names, emails and phone numbers).

To use your application's logger (for example in Rails):

```ruby
Tablecheck.configure do |config|
  config.logger = Rails.logger
end
```

To turn logging off entirely:

```ruby
Tablecheck.configure do |config|
  config.logger = nil
end
```

You can also pass a logger to a single client instance:

```ruby
client = Tablecheck::Client.new(api_key: "API_KEY", logger: MyLogger.new)
```

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake spec` to run the tests. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

For a full end-to-end interactive example, see:

- `docs/distribution-v1-reservation-flow-zh.md`

## Contributing

Bug reports and pull requests are welcome on GitHub at the project's repository.

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
