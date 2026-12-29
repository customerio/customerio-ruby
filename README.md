<p align=center>
  <a href="https://customer.io">
    <img src="https://avatars.githubusercontent.com/u/1152079?s=200&v=4" height="60">
  </a>
</p>

[![Gitpod Ready-to-Code](https://img.shields.io/badge/Gitpod-Ready--to--Code-blueviolet?logo=gitpod)](https://gitpod.io/#https://github.com/customerio/customerio-ruby/)
[![ci](https://github.com/customerio/customerio-ruby/actions/workflows/main.yml/badge.svg)](https://github.com/customerio/customerio-ruby/actions/workflows/main.yml)

# Customer.io Ruby

A ruby client for the [Customer.io Journeys Track API](https://customer.io/docs/api/track/).

Supported Ruby versions are the actively maintained Ruby lines, starting at Ruby 3.3.

## Installation

Add this line to your application's Gemfile:

    gem 'customerio'

And then execute:

    $ bundle

Or install it yourself:

    $ gem install customerio

## Usage

### Before we get started: API client vs. JavaScript snippet

It's helpful to know that everything below can also be accomplished
through the [Customer.io JavaScript client](https://docs.customer.io/integrations/data-in/connections/javascript/js-source/).

In many cases, using the JavaScript snippet will be easier to integrate with
your app, but there are several reasons why using the API client is useful:

* You're not planning on triggering emails based on how customers interact with
  your website (e.g. users who haven't visited the site in X days)
* You're using the javascript snippet, but have a few events you'd like to
  send from your backend system.  They will work well together!
* You'd rather not have another javascript snippet slowing down your frontend.
  Our snippet is asynchronous (doesn't affect initial page load) and very small, but we understand.

In the end, the decision on whether or not to use the API client or
the JavaScript snippet should be based on what works best for you.
You'll be able to integrate **fully** with [Customer.io](https://customer.io) with either approach.

### Quick start

Create a client with your secret key (`sk_…`). It sends tracking calls to the Track API and transactional messages to the App API, and picks the US or EU region from the key.

```ruby
cio = Customerio::UnifiedClient.new(ENV["CIO_API_KEY"])

cio.identify(id: "user_123", email: "a@example.com")
cio.track("user_123", "order_completed")
cio.send_email(Customerio::SendEmailRequest.new(
  to: "a@example.com",
  identifiers: { id: "user_123" },
  transactional_message_id: 5
))
```

A `pk_` or `sk_` key belongs to one region, so passing `Customerio::Regions::US` or `Customerio::Regions::EU` when it disagrees with the key raises `ArgumentError`. A custom `Customerio::Regions::Region` is used as given. Every URL (`track_url`, `api_url` and a custom region's) must start with `https://`. Legacy App API keys also work here for transactional calls; they default to `Customerio::Regions::US` unless you pass `region:`. Tracking calls on Pipelines workspaces need a source-bound `pk_` or `sk_` key.

`identify`, `track`, `track_anonymous`, `pageview`, `unsubscribe`, the `send_*` methods and `trigger_broadcast` are on the client directly. The rest of the Track and App API are on `cio.track_client` and `cio.api_client`.

If the key can't do what you asked, the call raises `Customerio::KeyCapabilityError`. A public key (`pk_…`) raises it before any request when you send a transactional message or trigger a broadcast. A 401 or 403 from the server is re-raised as a `KeyCapabilityError` too, with the original error as `cause`.

```ruby
begin
  cio.send_email(request)
rescue Customerio::KeyCapabilityError => e
  puts e.capability, e.message # :transactional, "The server refused this request to send transactional messages ..."
end
```

### Setup

Create an instance of the client with your [Customer.io credentials](https://fly.customer.io/settings/api_credentials).

If you're using Rails, create an initializer `config/initializers/customerio.rb`:

```ruby
$customerio = Customerio::Client.new("YOUR SITE ID", "YOUR API SECRET KEY", region: Customerio::Regions::US)
```

`region` is optional and takes one of two values—`US` or `EU`. If you do not specify your region, we assume that your account is based in the US (`US`). If your account is based in the EU and you do not provide the correct region (`EU`), we'll route requests to our EU data centers accordingly, however this may cause data to be logged in the US. 

#### Timeouts

Both clients accept a `timeout` option (in seconds) that controls the HTTP connect and read timeouts. The default is 10 seconds.

```ruby
# Track API client with a 3-second timeout
$customerio = Customerio::Client.new("YOUR SITE ID", "YOUR API SECRET KEY", timeout: 3)

# Transactional API client with a 3-second timeout
client = Customerio::APIClient.new("your API key", timeout: 3)
```

When a request exceeds the timeout, Ruby raises `Net::OpenTimeout` (connection phase) or `Net::ReadTimeout` (waiting for response). You can rescue both:

```ruby
begin
  $customerio.identify(id: 5, email: "person@example.com")
rescue Net::OpenTimeout, Net::ReadTimeout => e
  # handle timeout
end
```

### Identify logged in customers

Tracking data of logged in customers is a key part of [Customer.io](https://customer.io). In order to
send triggered emails, we must know the email address of the customer.  You can
also specify any number of customer attributes which help tailor [Customer.io](https://customer.io) to your
business.

Attributes you specify are useful in several ways:

* As customer variables in your triggered emails.  For instance, if you specify
the customer's name, you can personalize the triggered email by using it in the
subject or body.

* As a way to filter who should receive a triggered email.  For instance,
if you pass along the current subscription plan (free / basic / premium) for your customers, you can
set up triggers which are only sent to customers who have subscribed to a
particular plan (e.g. "premium").

You'll want to identify your customers when they sign up for your app and any time their
key information changes. This keeps [Customer.io](https://customer.io) up to date with your customer information.

```ruby
# Arguments
# attributes (required) - a hash of information about the customer. You can pass any
#                         information that would be useful in your triggers. You 
#                         must at least pass in an id, email, and created_at timestamp.

$customerio.identify(
  :id => 5,
  :email => "bob@example.com",
  :created_at => customer.created_at.to_i,
  :first_name => "Bob",
  :plan => "basic"
)
```

### Updating customers: Changing identifiers

You can use the identify operation to update customers.
If you need to change the `id` or `email` identifiers for a customer,
you will need to pass in the `cio_id` identifier.
`cio_id` is a unique identifier set by Customer.io, used to reference a person,
and cannot be changed.

E.g.: if the customer created in the identify operation above was given the `cio_id` of `"f000000d"`, you could change its ID and email address using:

```ruby
$customerio.identify(
  :cio_id => "f000000d",
  :id => 1005,
  :email => "bob.fullname@example.com"
)
```

This method requires either the `id` or `cio_id` for the person. It does not work with email addresses.

You can also use this method to make other updates to the person using the `cio_id`.

### Updating customers: Using email address

If you need to identify a person using their email address, then you can do so
by passing in a customer ID to the `identify` method. This allows you to specify
a customer ID that is different than the one used in the `id` attribute. E.g.:

```ruby
# Arguments
# customer_id (required) - the customer ID to use for this customer, may be an id, email address, or the cio_id.
#                         This will be used to construct the URL but not sent in the body attributes.
# attributes (required) - a hash of information about the customer. You can pass any
#                         information that would be useful in your triggers. You
#                         must at least pass in an id, email, and created_at timestamp.

$customerio.identify(
  :customer_id => "bob@example.com",
  :location => "Australia"
)
```

Note:

 * If you want to use the `cio_id` in the `customer_id` field of `identify_customer_id`, you will need to prefix it with `"cio_"`. E.g.: `"cio_f000000d"` for a `cio_id` of `f000000d`.
 * The `identify` method can identify the person using one of `customer_id`, `cio_id` or `id`. The order of precedence is `customer_id` > `cio_id` > `id`.

### Deleting customers

Deleting a customer will remove them, and all their information from
Customer.io.  Note: if you're still sending data to Customer.io via
other means (such as the javascript snippet), the customer could be
recreated.

```ruby
# Arguments
# customer_id (required) - a unique identifier for the customer.  This
#                          should be the same id you'd pass into the
#                          `identify` command above.

$customerio.delete(5)
```

### Merge duplicate customer profiles

When you merge two people, you pick a primary person and merge a secondary, duplicate person into it. The primary person remains after the merge and the secondary is deleted. This process is permanent: you cannot recover the secondary person.

The first and third parameters represent the identifier for the primary and secondary people respectively—one of `id`, `email`, or `cio_id`. The second and fourth parameters are the identifier values for the primary and secondary people respectively.

```ruby
# $customerio.merge_customers("primaryType", "primaryIdentifier", "secondaryType", "secondaryIdentifier")
# primaryType / secondaryType are one of "id", "email", or "cio_id"
# primaryIdentifier / secondaryIdentifier are the identifier value corresponding to the type.

# merge customer "cperson@gmail.com" into "cool.person@company.com"
$customerio.merge_customers("email", "cool.person@company.com", "email", "cperson@gmail.com")
```

### Tracking a custom event

Now that you're identifying your customers with [Customer.io](https://customer.io), you can now send events like
"purchased" or "watchedIntroVideo".  These allow you to more specifically target your users
with automated emails, and track conversions when you're sending automated emails to
encourage your customers to perform an action.

```ruby
# Arguments
# customer_id (required) - the id of the customer who you want to associate with the event.
# name (required)        - the name of the event you want to track.
# attributes (optional)  - any related information you'd like to attach to this
#                          event. These attributes can be used in your triggers to control who should
#                          receive the triggered email. You can set any number of data values.

$customerio.track(5, "purchase", { :type => "socks", :price => "13.99" })
```

**Note:** If you want to track events which occurred in the past, you can pass a `timestamp` keyword argument
(in seconds since the epoch), and we'll use that as the date the event occurred.

```ruby
$customerio.track(5, "purchase", { :type => "socks", :price => "13.99" }, timestamp: 1365436200)
```

#### Deduplicating events

You can provide a [ULID](https://github.com/ulid/spec) `id` to deduplicate events. If two events have the same `id`, Customer.io won't process the event a second time.

```ruby
$customerio.track(5, "purchase", { :type => "socks" }, id: "01BX5ZZKBKACTAV9WEVGEMMVRY")

$customerio.track_anonymous("anon-id", "purchase", { :type => "socks" }, id: "01BX5ZZKBKACTAV9WEVGEMMVRY")
```

You can also pass `timestamp` as a keyword argument (epoch seconds) instead of including it in the attributes hash:

```ruby
$customerio.track(5, "purchase", { :type => "socks" }, timestamp: 1561231234)

$customerio.track(5, "purchase", { :type => "socks" }, id: "01BX5ZZKBKACTAV9WEVGEMMVRY", timestamp: 1561231234)
```

#### Event types

Every event has a type: `page` for a website page view, `screen` for a mobile app screen view, or `event` for anything else. `track` and `track_anonymous` send an `event` unless you pass the optional `event_type` keyword argument. For `page` and `screen` events, `name` is the page or screen the person viewed. `event_type` is sent as the event's `type` and is separate from a `type` key in the attributes:

```ruby
$customerio.track(5, "/pricing", { :plan => "pro" }, event_type: "page")

$customerio.track_anonymous("anon-id", "Home", {}, event_type: "screen")
```

### Tracking anonymous events

You can also send anonymous events, for situations where you don't yet have a customer record yet. An anonymous event requires an `anonymous_id` representing the unknown person and an event `name`. When you identify a person, you can set their `anonymous_id` attribute. If [event merging](https://customer.io/docs/anonymous-events/#turn-on-merging) is turned on in your workspace, and the attribute matches the `anonymous_id` in one or more events that were logged within the last 30 days, we associate those events with the person.

Anonymous events cannot trigger campaigns by themselves. To trigger a campaign, the anonymous event must be associated with a person within 72 hours of the `track_anonymous` request.

```ruby
# Arguments
# anonymous_id (required, nullable) - the id representing the unknown person.
# name (required)                   - the name of the event you want to track.
# attributes (optional)             - related information you want to attach to the event.

$customerio.track_anonymous(anonymous_id, "product_view", { :type => "socks" })
```

Use the `recipient` attribute to specify the email address to send the messages to. [See our documentation on how to use anonymous events for more details](https://customer.io/docs/invite-emails/).

#### Anonymous invite events

If you previously sent [invite events](https://customer.io/docs/anonymous-invite-emails/), you can achieve the same functionality by sending an anonymous event with `nil` for the anonymous identifier. To send anonymous invites, your event *must* include a `recipient` attribute. 

```ruby
$customerio.track_anonymous(nil, "invite", { :recipient => "new.person@example.com" })
```

### Adding a mobile device

To send push notifications, you can add ios and android device tokens to a customer:

```ruby
$customerio.add_device(5, "my_ios_device_id", "ios")
$customerio.add_device(5, "my_android_device_id", "android")
```

Optionally, `last_used` can be passed in to specify the last touch of the device. Otherwise, this attribute is set by the API.

```ruby
$customerio.add_device(5, "my_ios_device_id", "ios", {:last_used=>Time.now.to_i})
```

### Removing a mobile device

Deleting a device token will remove it from the associated customer to stop further push notifications from being sent for that device

```ruby
$customerio.delete_device(5, "my_device_token")
```

### Tracking delivery metrics

Report delivery metrics using the `track_delivery_metric` method, which calls the `/api/v1/metrics` endpoint. This replaces the deprecated `/push/events` endpoint (`track_push_notification_event`). The `delivery_id` is required. Valid metrics are: `opened`, `clicked`, `converted`, `delivered`, `bounced`, `deferred`, `dropped`, `spammed`.

```ruby
$customerio.track_delivery_metric("opened", delivery_id: "RPILAgUBcRillFPDbQQ=")

$customerio.track_delivery_metric("clicked", {
  delivery_id: "RPILAgUBcRillFPDbQQ=",
  timestamp: 1561231234,
  href: "https://example.com/link",
  recipient: "user@example.com"
})

$customerio.track_delivery_metric("bounced", {
  delivery_id: "RPILAgUBcRillFPDbQQ=",
  reason: "mailbox full"
})
```

### Suppress a user

Deletes the customer with the provided id if it exists and suppresses all future events and identifies for that customer.

```ruby
$customerio.suppress(5)
```

### Unsuppress a user

Start tracking events and identifies again for a previously suppressed customer. Note when a user is suppressed thier history is deleted and unsupressing them wil not recover that history.

```ruby
$customerio.unsuppress(5)
```

### Unsubscribe a person from a delivery

If you host your own unsubscribe page, `unsubscribe` sets the `unsubscribed` attribute of the person a delivery went to and attributes the unsubscribe to that delivery. Pass the delivery's id (the `CIO-Delivery-ID`); pass `false` as the second argument to set the attribute back to `false`. The request goes to `/unsubscribe/{delivery_id}` at the Track API host root and doesn't need credentials.

```ruby
$customerio.unsubscribe("RPILAgUBcRhIBqSfeiIwdIYJKxTY")

$customerio.unsubscribe("RPILAgUBcRhIBqSfeiIwdIYJKxTY", false)
```

This sets the global `unsubscribed` attribute only. If you manage subscriptions with your own attributes, update those with `identify`.

### Add or remove people in a manual segment

Add people to a manual segment, or remove them, by the segment's numeric id. Pass up to 1000 identifiers per call, all of the kind the optional `id_type` names: `"id"` (the default), `"email"`, `"cio_id"` or `"phone"` (E.164 format, like `"+14165552368"`). `email` and `phone` work only when they are identifiers in your workspace.

```ruby
$customerio.add_customers_to_segment(4, ["5", "6"])
$customerio.remove_customers_from_segment(4, ["jane@example.com"], Customerio::IdentifierType::EMAIL)
```

The API doesn't check that the people exist and doesn't create profiles. Data-driven segments can't be changed this way. With the one-key client, these calls are on `cio.track_client`.

### Batch operations

You can send up to 500KB of operations in a single request using the [Track v2 batch endpoint](https://customer.io/docs/api/track/#tag/Track-v2/operation/batch). Each operation can identify, track events, or delete people and objects.

```ruby
$customerio.batch([
  {
    type: "person",
    identifiers: { id: "42" },
    action: "identify",
    attributes: { first_name: "Jane", plan: "premium" },
  },
  {
    type: "person",
    identifiers: { id: "42" },
    action: "event",
    name: "purchase",
    data: { amount: 99 },
  },
  {
    type: "person",
    identifiers: { id: "99" },
    action: "delete",
  },
])
```

See the [Track v2 API docs](https://customer.io/docs/api/track/#tag/Track-v2/operation/batch) for the full list of supported actions and fields.

To send a single operation, pass it to `entity`. It takes the same shape as one item of a batch, and the request must be smaller than 32KB.

```ruby
$customerio.entity(
  type: "person",
  identifiers: { id: "42" },
  action: "identify",
  attributes: { first_name: "Jane", plan: "premium" },
)
```

### Find your account region

`get_account_region` returns the region of the account your credentials belong to, as `{ "url" => ..., "region" => ..., "environment_id" => ... }`: `url` is the Track API URL to use (`https://track.customer.io` or `https://track-eu.customer.io`), `region` is `"us"` or `"eu"`, and `environment_id` is the id of the workspace the credentials are for.

```ruby
region = $customerio.get_account_region
puts region["region"], region["url"]
```

### Submit a form

`submit_form(form_id, data)` submits a form response on behalf of a person. `data` holds the form fields, with String values, and must include one identifier, `id` or `email` (depending on the identifiers your workspace supports). A person who doesn't exist yet is created. If Customer.io doesn't recognize the `form_id`, it creates a new form connection, found on the *Connections* tab of the *Integrations* page. The API answers 204 No Content.

```ruby
$customerio.submit_form("contact_us", { email: "person@example.com", first_name: "Jane" })
```

With the one-key client, `entity`, `get_account_region` and `submit_form` are on `cio.track_client`.

### Send Transactional Messages

To use the Customer.io [Transactional API](https://customer.io/docs/transactional-api), create an instance of the API client using an [app key](https://customer.io/docs/managing-credentials#app-api-keys) and create a request object of your message type.

#### Email

Create a new `SendEmailRequest` object containing:

* `transactional_message_id`: the ID of the transactional message you want to send, or the `body`, `from`, and `subject` of a new message.
* `to`: the email address of your recipients 
* an optional `identifiers` object containing the `email` and/or `id` of your recipient. If the person you reference by email or ID does not exist, Customer.io creates them. You can leave `identifiers` out when `to` is a single address: Customer.io then uses that address as the person's `email` identifier. Leave the key out rather than setting it to `nil`, which the API refuses.
* a `message_data` object containing properties that you want reference in your message using liquid.
* You can also send attachments with your message. Use `attach` to encode attachments.

Use `send_email` referencing your request to send a transactional message. [Learn more about transactional messages and `SendEmailRequest` properties](https://customer.io/docs/transactional-api).


```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

request = Customerio::SendEmailRequest.new(
  to: "person@example.com",
  transactional_message_id: "3",
  message_data: {
    name: "Person",
    items: {
      name: "shoes",
      price: "59.99",
    },
    products: [],
  },
  identifiers: {
    email: "person@example.com",
  },
)

file = File.open('<file-path>', 'r')
request.attach("filename", file.read)

begin
  response = client.send_email(request)
  puts response
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

#### Push

Create a new `SendPushRequest` object containing:

* `transactional_message_id`: the ID or trigger name of the transactional message you want to send.
* an `identifiers` object containing the `id` or `email` of your recipient. If the profile does not exist, Customer.io creates it.

Use `send_push` referencing your request to send a transactional message. [Learn more about transactional messages and `SendPushRequest` properties](https://customer.io/docs/transactional-api).


```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

request = Customerio::SendPushRequest.new(
  transactional_message_id: "3",
  message_data: {
    name: "Person",
    items: {
      name: "shoes",
      price: "59.99",
    },
    products: [],
  },
  identifiers: {
    id: "2",
  },
)

begin
  response = client.send_push(request)
  puts response
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

#### WhatsApp

Create a new `SendWhatsAppRequest` object containing:

* `transactional_message_id`: the ID or trigger name of the transactional message you want to send.
* an `identifiers` object containing the `id` or `email` of your recipient. If the profile does not exist, Customer.io creates it.

`to` is the WhatsApp number in E.164 format.

Use `send_whatsapp` referencing your request to send a transactional message. [Learn more about transactional messages and `SendWhatsAppRequest` properties](https://customer.io/docs/transactional-api).


```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

request = Customerio::SendWhatsAppRequest.new(
  transactional_message_id: "3",
  to: "+15551234567",
  message_data: {
    name: "Person",
  },
  identifiers: {
    id: "2",
  },
)

begin
  response = client.send_whatsapp(request)
  puts response
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

#### SMS

Create a new `SendSMSRequest` object containing:

* `transactional_message_id`: the ID or trigger name of the transactional message you want to send.
* an `identifiers` object containing the `id` or `email` of your recipient. If the profile does not exist, Customer.io creates it.

`to` is the phone number in E.164 format.

Use `send_sms` referencing your request to send a transactional message. [Learn more about transactional messages and `SendSMSRequest` properties](https://customer.io/docs/transactional-api).


```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

request = Customerio::SendSMSRequest.new(
  transactional_message_id: "3",
  to: "+15551234567",
  message_data: {
    name: "Person",
  },
  identifiers: {
    id: "2",
  },
)

begin
  response = client.send_sms(request)
  puts response
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

#### In-app

Create a new `SendInAppRequest` object containing:

* `transactional_message_id`: the ID or trigger name of the transactional message you want to send.
* an `identifiers` object containing the `id` or `email` of your recipient. If the profile does not exist, Customer.io creates it.

Use `send_in_app` referencing your request to send a transactional message. [Learn more about transactional messages and `SendInAppRequest` properties](https://customer.io/docs/transactional-api).


```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

request = Customerio::SendInAppRequest.new(
  transactional_message_id: "3",
  message_data: {
    name: "Person",
  },
  identifiers: {
    id: "2",
  },
)

begin
  response = client.send_in_app(request)
  puts response
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

#### Inbox

Create a new `SendInboxMessageRequest` object containing:

* `transactional_message_id`: the ID or trigger name of the transactional message you want to send.
* an `identifiers` object containing the `id` or `email` of your recipient. If the profile does not exist, Customer.io creates it.

Use `send_inbox_message` referencing your request to send a transactional message. [Learn more about transactional messages and `SendInboxMessageRequest` properties](https://customer.io/docs/transactional-api).


```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

request = Customerio::SendInboxMessageRequest.new(
  transactional_message_id: "3",
  message_data: {
    name: "Person",
  },
  identifiers: {
    id: "2",
  },
)

begin
  response = client.send_inbox_message(request)
  puts response
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

With the one-key client, `send_sms`, `send_in_app` and `send_inbox_message` are on the client directly, like `cio.send_sms(request)`.

### Read and update transactional messages

You can look up your transactional messages, their content and their metrics using the `APIClient`. Ids are the numeric ids of the message and of its content variants, as an Integer or a String of digits. A `language` is a code like `"fr"`; an empty string means the default language.

* `list_transactional_messages`: every transactional message in the workspace, without its content.
* `get_transactional_message(transactional_id)`: one message's settings.
* `get_transactional_message_contents(transactional_id)`: the message's content variants, one per language.
* `get_transactional_message_content(transactional_id, content_id)`: one content variant.
* `get_transactional_message_language(transactional_id, language)`: the variant in one language.
* `get_transactional_message_deliveries(transactional_id, options = {})`: the messages it sent. `options` takes `:start` (the `next` cursor from the previous page), `:limit`, `:metric`, `:start_ts`, `:end_ts` and `:get_tracked_responses`.
* `get_transactional_message_metrics(transactional_id, options = {})`: delivery metrics over time. `options` takes `:period` (`"hours"`, `"days"`, `"weeks"` or `"months"`) and `:steps`.
* `get_transactional_message_link_metrics(transactional_id, options = {})`: link clicks over time. `options` takes `:period`, `:steps` and `:unique`, `true` to count each person's clicks once.

Each call returns the parsed response, and other `options` keys are not sent.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  message = client.list_transactional_messages["messages"].first
  puts message["id"], message["name"]

  page = client.get_transactional_message_deliveries(message["id"], limit: 10, metric: "delivered")
  puts page["messages"].length, page["next"]

  metrics = client.get_transactional_message_metrics(message["id"], period: "days", steps: 7)
  puts metrics["metric"]["series"]
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

To change a message's content, `update_transactional_message_content(transactional_id, content_id, data)` and `update_transactional_message_language(transactional_id, language, data)` take a Hash of the fields to change, like `{ subject: "Your order shipped", body: "..." }`. Only the fields you send change, and every later send uses the updated variant.

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.list_transactional_messages`.

### Trigger Broadcasts

You can trigger [API-triggered broadcasts](https://customer.io/docs/api-triggered-broadcasts/) using the `APIClient`. Create a `TriggerBroadcastRequest` with the broadcast's numeric ID and optional audience/data parameters.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

request = Customerio::TriggerBroadcastRequest.new(
  broadcast_id: 12,
  emails: ["recipient@example.com"],
  data: {
    headline: "Roadrunner spotted in Albuquerque!",
    date: 1511315635,
  },
  email_add_duplicates: false,
  email_ignore_missing: false,
  id_ignore_missing: false,
)

begin
  response = client.trigger_broadcast(request)
  puts response
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

You can target the broadcast audience in several ways. Only one audience option can be present per request:

- `recipients`: a hash with filter conditions (e.g., `{ segment: { id: 7 } }`)
- `emails`: an array of email addresses
- `ids`: an array of customer IDs
- `phones`: an array of phone numbers, matched to the `phone` attribute of people in your workspace (include the country code)
- `per_user_data`: an array of per-user objects
- `data_file_url`: a URL to a JSON lines file

If you omit the audience option, the broadcast uses its default audience configured in the UI.

To send by phone number, pass `phones`. By default a number that matches no person, or that more than one person holds, fails the trigger: set `phone_ignore_missing: true` to skip numbers that match no one, and `phone_add_duplicates: true` to send to every person who holds a number. Both flags also apply to the `phone` key in `per_user_data` and `data_file_url` entries.

```ruby
request = Customerio::TriggerBroadcastRequest.new(
  broadcast_id: 12,
  phones: ["+12065550101", "+14155550102"],
  data: { headline: "Roadrunner spotted in Albuquerque!" },
  phone_ignore_missing: true,
)

client.trigger_broadcast(request)
```

You can also schedule the send, let it expire, pace it, or narrow the audience. These options are sent as given:

- `scheduled_at`: a Unix timestamp in seconds. Omit it or pass `0` to send now. The API refuses a time more than 5 minutes in the past.
- `expires_after`: a number of seconds, up to 30 days, after which messages that haven't gone out yet are dropped. It runs from `scheduled_at`, or from the request when you don't schedule. A rate-limited send without it expires after 30 days.
- `rate_limit`: a hash with `rate` (people per period, from 1 to 10000000), `period` (`"minute"`, `"hour"` or `"day"`) and an optional `spread` (`true` by default: people enter at an even pace across the period; `false`: the whole `rate` enters at the start of each period).
- `filter`: a hash of `segment`, `attribute` and `device_attribute` conditions, combined with `and`, `or` and `not`, that keeps only the people who also match it. It needs `recipients` or a non-empty `ids`, `emails`, `phones`, `per_user_data` or `data_file_url`.

```ruby
request = Customerio::TriggerBroadcastRequest.new(
  broadcast_id: 12,
  ids: ["person_1", "person_2"],
  scheduled_at: Time.now.to_i + 3600,
  expires_after: 3600,
  rate_limit: { rate: 1000, period: "hour" },
  filter: { device_attribute: { field: "id", operator: "exists" } },
)

client.trigger_broadcast(request)
```

To cancel a scheduled trigger before it fires, pass the broadcast id and the trigger's `id` from the `trigger_broadcast` response to `cancel_broadcast_trigger(broadcast_id, trigger_id)`. It returns the parsed response, `{ "trigger" => {...} }`, with `cancelled_at` set. The API answers 409 once the broadcast is resolving its audience, sending without a `rate_limit`, or sent; a rate-limited send can be canceled while it sends, and people who already entered continue through the broadcast. Canceling a trigger doesn't cancel the broadcast, so you can trigger it again.

```ruby
trigger = client.trigger_broadcast(request)

begin
  canceled = client.cancel_broadcast_trigger(12, trigger["id"])
  puts canceled["trigger"]["cancelled_at"]
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

### Read and update broadcasts

You can look up your API-triggered broadcasts, their triggers, messages and metrics, and change their actions, using the `APIClient`. Ids are the numeric ids of the broadcast and of its actions, as an Integer or a String of digits. A `language` is a code like `"fr"`; an empty string means the default language.

* `list_broadcasts`: every API-triggered broadcast in the workspace.
* `get_broadcast(broadcast_id)`: one broadcast.
* `get_broadcast_triggers(broadcast_id, options = {})`: the times the broadcast was triggered, newest first, 10 at a time. `options` takes `:limit` and `:start`, a trigger id: only older triggers are returned, so pass the last id of the previous page. Stop when that last id is 1: a `:start` of 1 returns the newest page again, so following it loops forever.
* `get_broadcast_trigger_status(broadcast_id, trigger_id)`: one trigger: when it was created, scheduled, processed or canceled.
* `get_broadcast_trigger_errors(broadcast_id, trigger_id, options = {})`: the errors a trigger produced, such as problems in its audience or data file, each a String like `"line 2: ..."`. `options` takes `:start` (the `next` value from the previous page) and `:limit`. Stop when `next` is 0 or `errors` is empty: a `:start` of 0 returns the first page again, so following `next` loops forever.
* `get_broadcast_actions(broadcast_id, options = {})`: the broadcast's actions, one per language variant of each message, 10 at a time. `options` takes `:start` (the `next` cursor from the previous page), `:limit` and `:sort` (`"desc"` for the newest first).
* `get_broadcast_action(broadcast_id, action_id)`: one action.
* `get_broadcast_action_language(broadcast_id, action_id, language)`: an action's translation in one language.
* `get_broadcast_messages(broadcast_id, options = {})`: the messages the broadcast sent. `options` takes `:start` (the `next` cursor from the previous page), `:limit`, `:metric`, `:type` (a channel, like `"email"`), `:start_ts`, `:end_ts` and `:get_tracked_responses`.
* `get_broadcast_metrics(broadcast_id, options = {})`: delivery metrics over time. `options` takes `:period` (`"hours"`, `"days"`, `"weeks"` or `"months"`), `:steps` and `:type`.
* `get_broadcast_metrics_links(broadcast_id, options = {})`: link clicks over time. `options` takes `:period`, `:steps` and `:unique`, `true` to count each person's clicks once.
* `get_broadcast_action_metrics(broadcast_id, action_id, options = {})` and `get_broadcast_action_metrics_links(broadcast_id, action_id, options = {})`: the same for one action. They take `:period` and `:steps`, and the link metrics also take `:unique`; the channel comes from the action.

Each call returns the parsed response, and other `options` keys are not sent.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  broadcast = client.list_broadcasts["broadcasts"].first
  puts broadcast["id"], broadcast["name"]

  metrics = client.get_broadcast_metrics(broadcast["id"], period: "days", steps: 7)
  puts metrics["metric"]["series"]

  page = client.get_broadcast_messages(broadcast["id"], limit: 10, type: "email")
  puts page["messages"].length, page["next"]
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

To change an action, `update_broadcast_action(broadcast_id, action_id, data)` and `update_broadcast_action_language(broadcast_id, action_id, language, data)` take a Hash of the fields to change, like `{ subject: "This week", body: "..." }`, or `{ sending_state: "off" }` to stop sending it (`"automatic"`, `"draft"` or `"off"`). Only the fields you send change, and later triggers use the updated action. Each returns the parsed response, `{ "action" => {...} }`.

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.list_broadcasts`.

### Look up customers

You can find people and read their profiles using the `APIClient`. A `customer_id` is a person's `id`, as a String or an Integer. To look a person up by another identifier, pass `id_type:` in `options`: `"id"`, `"email"`, `"phone"` or `"cio_id"` (`email` and `phone` work when they are identifiers in your workspace).

* `get_customers_by_email(email)`: the people with this email address.
* `search_customers(filter, options = {})`: the people who match a filter of segments and attributes, 50 at a time. `options` takes `:start` (the `next` cursor from the previous page) and `:limit`, up to 1000.
* `get_customers_attributes(ids, options = {})`: the attributes and devices of up to 100 people. `options` takes `:id_type`.
* `get_customer_attributes(customer_id, options = {})`: one person's attributes, devices and identifiers.
* `get_customer_segments(customer_id, options = {})`: the segments the person belongs to.
* `get_customer_relationships(customer_id, options = {})`: the objects the person is related to. `options` also takes `:start` and `:limit`.
* `get_customer_activities(customer_id, options = {})`: the person's activities, 10 at a time. `options` also takes `:start`, `:limit`, `:type` (like `"event"`) and `:name` (an event or attribute name).
* `get_customer_messages(customer_id, options = {})`: the messages sent to the person, from the last 6 months unless you set a window. `options` also takes `:start`, `:limit`, `:start_ts` and `:end_ts`.
* `get_customer_subscription_preferences(customer_id, options = {})`: the person's subscription topics. `options` also takes `:language`, like `"fr"`, for translated topic names.
* `get_customer_optouts(customer_id)`: the senders the person has opted out of, on each channel. Here `customer_id` is an `id` or a `cio_id`.

Each call returns the parsed response, and other `options` keys are not sent.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  people = client.search_customers({ and: [{ segment: { id: 4 } }] }, limit: 10)
  puts people["identifiers"].length, people["next"]

  customer = client.get_customer_attributes("person@example.com", id_type: "email")["customer"]
  puts customer["attributes"]

  segments = client.get_customer_segments(customer["identifiers"]["id"])["segments"]
  puts segments.map { |segment| segment["name"] }
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

To opt a person out of senders, or back in to them, call `update_customer_optouts(customer_id, optouts)` with one Hash per sender: `:from`, `:optout` (`true` to opt out, `false` to opt back in) and an optional `:channel`, `"sms"` (the default) or `"whatsapp"`. Here too `customer_id` is an `id` or a `cio_id`. It returns `nil`, and the change can take a moment to show in `get_customer_optouts`.

```ruby
client.update_customer_optouts("5", [{ from: "+15551234567", optout: true, channel: "sms" }])
```

To list everyone in the workspace who has opted out of a sender, call `list_optouts(options = {})`. Each item is a person, with `customer_id`, `cio_id` and `optouts` (their senders, each with `channel` and `from`). `options` takes `:from` (only people opted out of that sender, on any channel), `:limit` (up to 1000, 100 by default) and `:start`, the `next` value of the previous page; `next` is absent or empty on the last page.

```ruby
page = client.list_optouts(from: "+15551234567", limit: 100)
loop do
  page["optouts"].each { |person| puts person["customer_id"], person["optouts"].length }
  break if page["next"].to_s.empty?

  page = client.list_optouts(from: "+15551234567", limit: 100, start: page["next"])
end
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.get_customer_attributes("5")`.

### Look up and manage segments

You can list your segments and read one segment's details, size, members and what uses it with the `APIClient`. A `segment_id` is the segment's numeric id, as an Integer or a String of digits.

* `list_segments`: every segment in the workspace.
* `get_segment(segment_id)`: one segment, like its name, type and state.
* `get_segment_customer_count(segment_id)`: how many people are in the segment.
* `get_segment_membership(segment_id, options = {})`: the people in the segment, 1000 at a time. `options` takes `:start` (the `next` cursor from the previous page; an empty `next` means the last page) and `:limit`, up to 30000. A page with nobody on it has `nil` for `ids` and `identifiers`.
* `get_segment_used_by(segment_id)`: the ids of the automations (`campaigns`) and one-time sends (`sent_newsletters`, `draft_newsletters`) that use the segment.

Each call returns the parsed response, and other `options` keys are not sent.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  segment = client.list_segments["segments"].first
  puts segment["id"], segment["name"]

  puts client.get_segment_customer_count(segment["id"])["count"]

  page = client.get_segment_membership(segment["id"], limit: 100)
  people = page["identifiers"] || []
  puts people.length, page["next"]
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

To create an empty manual segment, call `create_segment(name, description = nil)`; it returns `{ "segment" => {...} }` with the new segment's `id`. Add people to it with the Track client's `add_customers_to_segment` (see [Add or remove people in a manual segment](#add-or-remove-people-in-a-manual-segment)). `delete_segment(segment_id)` deletes a manual segment and returns `nil`. Data-driven and snapshot segments can't be created or deleted this way, and the API refuses to delete a segment that another segment, an automation, an unsent one-time send or a SQL import still uses.

```ruby
segment_id = client.create_segment("VIPs", "Top buyers")["segment"]["id"]
client.delete_segment(segment_id)
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.list_segments`.

### Export data

You can export people or deliveries to a CSV file using the `APIClient`. An export runs in the background: start it, poll `get_export` until its `status` is `"done"`, then ask `download_export` for a link to the file. An `export_id` is the export's numeric id, as an Integer or a String of digits.

* `create_customers_export(filters, attributes = nil)`: exports the people who match `filters`, built like the filter `search_customers` takes. `attributes` is an Array of attribute names to add as columns.
* `create_deliveries_export(options = {})`: exports messages. `options` takes one of `:newsletter_id`, `:campaign_id`, `:action_id`, `:template_id` or `:transactional_message_id` to pick the source (with several, only the first of `:action_id`, `:campaign_id`, `:template_id`, `:newsletter_id`, `:transactional_message_id` counts; with none, every delivery in the window), and `:start`, `:end`, `:attributes`, `:metric` and `:drafts` (`true` exports drafts instead of sent messages). Without `:start` it covers the last 6 months, or all of a one-time send; windows over 1 year are refused.
* `get_export(export_id)`: one export, with its `status` (`"pending"`, `"done"` or `"failed"`).
* `download_export(export_id)`: a link to the file that expires after 15 minutes; it doesn't fetch the file.
* `list_exports`: the recent exports, newest first. `exports` is `nil` when there are none.

Each call returns the parsed response, and other `options` keys are not sent.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  export = client.create_customers_export({ and: [{ segment: { id: 3 } }] }, ["email", "plan"])["export"]

  while export["status"] == "pending"
    sleep 10
    export = client.get_export(export["id"])["export"]
  end

  puts client.download_export(export["id"])["url"] if export["status"] == "done"
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

```ruby
export = client.create_deliveries_export(campaign_id: 46, metric: "delivered", start: 1717200000)["export"]
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.list_exports`.

### Read objects

You can find objects, like companies or accounts, and read them using the `APIClient`. An `object_type_id` is the type's numeric id from `list_object_types`, as an Integer or a String of digits. An `object_id` is the object's `object_id`, as a String or an Integer; to use its `cio_object_id` instead, pass `id_type: "cio_object_id"` in `options`.

* `list_object_types`: the object types in the workspace, each with the `id` the other calls take.
* `find_objects(object_type_id, filter, options = {})`: the objects of one type that match a filter, 50 at a time. Each `object_attribute` condition needs a `type_id` that matches `object_type_id`. `options` takes `:start` (the `next` cursor from the previous page) and `:limit`, up to 1000. It only reads.
* `get_object_attributes(object_type_id, object_id, options = {})`: one object's attributes, when each was set, and its identifiers.
* `get_object_relationships(object_type_id, object_id, options = {})`: the people related to the object, 50 at a time. `options` also takes `:start` and `:limit`.

Each call returns the parsed response, and other `options` keys are not sent.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  type = client.list_object_types["types"].find { |t| t["name"] == "Companies" }

  filter = { and: [{ object_attribute: { field: "plan", operator: "eq", value: "pro", type_id: type["id"] } }] }
  found = client.find_objects(type["id"], filter, limit: 10)

  found["ids"].each do |object_id|
    puts client.get_object_attributes(type["id"], object_id)["object"]["attributes"]
    puts client.get_object_relationships(type["id"], object_id)["cio_relationships"].length
  end
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.list_object_types`.

### List activities

You can list the activities across your workspace, like its activity log, using the `APIClient`. `list_activities(options = {})` returns them newest first, 10 at a time. Activity from the past 30 days is always there; older activity may not be. Every `options` key is optional:

* `:start` (the `next` cursor from the previous page) and `:limit`, up to 100.
* `:type`, like `"event"` or `"attribute_change"`, and `:name` (an event or attribute name), which works only together with `:type`.
* `:deleted`: `true` also lists the activities of people who were deleted.
* `:customer_id` keeps one person's activities; `:id_type` works as in [Look up customers](#look-up-customers).

The call returns the parsed response, and other `options` keys are not sent.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  page = client.list_activities(type: "event", name: "purchase", limit: 100)
  page["activities"].each { |activity| puts activity["type"], activity["timestamp"] }

  more = client.list_activities(type: "event", name: "purchase", limit: 100, start: page["next"])
  puts more["activities"].length

  mine = client.list_activities(customer_id: "person@example.com", id_type: "email")
  puts mine["activities"].length
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

With the one-key client, this call is on `cio.api_client`, like `cio.api_client.list_activities(limit: 10)`.

### Read messages

You can read the deliveries (individual messages) across your workspace using the `APIClient`. A `message_id` is a delivery's `id` String, like the `id` of an item from `list_messages`.

* `list_messages(options = {})`: deliveries newest first, with their metrics, 50 at a time. Without `:start_ts` and `:end_ts` it covers the last 6 months. Every `options` key is optional: `:start` (the `next` cursor from the previous page) and `:limit`, up to 1000; `:type`, a channel like `"email"`; `:metric`, like `"delivered"`; `:drafts` (`true` lists drafts instead of sent messages); one of `:campaign_id`, `:newsletter_id` or `:action_id`; `:start_ts` and `:end_ts` (Unix seconds); and `:get_tracked_responses` (`true` adds in-app survey responses).
* `get_message(message_id, options = {})`: one delivery and its metrics. `options` takes `:get_tracked_responses`.
* `get_archived_message(message_id)`: the archived copy of what was sent, like its recipient, subject and body. This call is limited to 100 a day.

Each call returns the parsed response, and other `options` keys are not sent.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  page = client.list_messages(campaign_id: 23, metric: "delivered", limit: 100)
  page["messages"].each { |message| puts message["id"], message["created"] }

  more = client.list_messages(campaign_id: 23, metric: "delivered", limit: 100, start: page["next"])
  puts more["messages"].length

  id = page["messages"].first["id"]
  puts client.get_message(id, get_tracked_responses: true)["message"]["metrics"]
  puts client.get_archived_message(id)["archived_message"]["subject"]
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.list_messages(limit: 10)`.

### Manage snippets

Snippets are pieces of reusable content, like a common footer for your emails. You can list, create, update and delete them with the `APIClient`. A snippet's `name` is unique in the workspace, and its `value` is plain text or Liquid; both are non-empty Strings, trimmed of leading and trailing whitespace by the API.

* `list_snippets`: every snippet in the workspace, each with its `name`, `value` and `updated_at`.
* `create_snippet(name, value)`: a new snippet. The API answers 422 when a snippet with that name already exists.
* `update_snippet(name, value)`: creates or updates the snippet with that name.
* `delete_snippet(name)`: deletes a snippet and returns `nil`. Only a snippet that is not in use can be deleted; the API answers 400 for one that is.

`list_snippets` returns `{ "snippets" => [...] }`, and `create_snippet` and `update_snippet` return `{ "snippet" => {...} }`.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  client.list_snippets["snippets"].each { |snippet| puts snippet["name"] }

  client.create_snippet("footer", "<p>Thanks for reading, {{ customer.first_name }}</p>")
  client.update_snippet("footer", "<p>Thanks for reading</p>")
  client.delete_snippet("footer")
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.list_snippets`.

### Manage reporting webhooks

Reporting webhooks post message and subscription events, like `email_delivered` or `customer_unsubscribed`, to a URL of yours as they happen. You can list, get, create, update and delete them with the `APIClient`. A webhook is a Hash with these fields, sent as given:

* `endpoint`: the URL to post events to, required when you create a webhook.
* `events`: the event types to post. An enabled webhook needs at least one.
* `name`: the webhook's name.
* `disabled`: `true` to stop posting events.
* `full_resolution`: `true` to post every open and click, `false` (the default) to post only unique ones.
* `with_content`: `true` to add the message content to `sent` events.

The calls:

* `list_reporting_webhooks`: every reporting webhook in the workspace, as `{ "reporting_webhooks" => [...] }`; the list is `nil` when there are none.
* `create_reporting_webhook(webhook)`: a new webhook. Unless `disabled` is `true`, it starts posting events as soon as it is created.
* `get_reporting_webhook(webhook_id)`: one webhook, by its numeric `id`.
* `update_reporting_webhook(webhook_id, updates)`: changes only the fields in `updates`; `events` replaces the whole list.
* `delete_reporting_webhook(webhook_id)`: deletes a webhook and returns `nil`.

`create_reporting_webhook`, `get_reporting_webhook` and `update_reporting_webhook` return the webhook itself, like `{ "id" => 4, "name" => "Deliveries", "endpoint" => "...", ... }`.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  webhook = client.create_reporting_webhook(
    name: "Deliveries",
    endpoint: "https://example.com/webhook",
    events: ["email_delivered", "email_bounced"],
  )

  client.update_reporting_webhook(webhook["id"], disabled: true)
  puts client.get_reporting_webhook(webhook["id"])["disabled"]

  (client.list_reporting_webhooks["reporting_webhooks"] || []).each { |hook| puts hook["name"] }

  client.delete_reporting_webhook(webhook["id"])
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.list_reporting_webhooks`.

### Read and update campaigns

You can look up your campaigns (automations), their actions, messages and metrics, and change their actions, using the `APIClient`. Ids are the numeric ids of the campaign and of its actions, as an Integer or a String of digits. A `language` is a code like `"fr"`; an empty string means the default language.

* `list_campaigns`: every campaign in the workspace.
* `get_campaign(campaign_id)`: one campaign.
* `get_campaign_actions(campaign_id, options = {})`: the campaign's actions, the tiles of its workflow, 10 at a time. `options` takes `:start` (the `next` cursor from the previous page), `:limit` and `:sort` (`"desc"` for the newest first).
* `get_campaign_action(campaign_id, action_id)`: one action.
* `get_campaign_action_language(campaign_id, action_id, language)`: an action's translation in one language.
* `get_campaign_messages(campaign_id, options = {})`: the messages the campaign sent, newest first, 50 at a time. Without `:start_ts` and `:end_ts` it covers the last 6 months. `options` takes `:start` (the `next` cursor from the previous page), `:limit` (up to 1000), `:type` (a channel, like `"email"`), `:metric`, `:drafts` (`true` lists drafts instead of sent messages), `:start_ts`, `:end_ts` and `:get_tracked_responses`.
* `get_campaign_metrics(campaign_id, options = {})`: delivery metrics over time. Send `version: "2"` with `:start` and `:end` (Unix seconds) and `:res` (`"hours"`, `"days"`, `"weeks"` or `"months"`) to set the window, and `:tz`, like `"America/New_York"`, for its time zone (UTC by default). `:type` limits it to one channel.
* `get_campaign_action_metrics(campaign_id, action_id, options = {})`: the same for one action, without `:type`: the channel comes from the action.
* `get_campaign_metrics_links(campaign_id, options = {})` and `get_campaign_action_metrics_links(campaign_id, action_id, options = {})`: link clicks over time, for the campaign or one action. `options` takes `:period` (`"hours"`, `"days"`, `"weeks"` or `"months"`), `:steps` and `:unique`, `true` to count each person's clicks once.
* `get_campaign_journey_metrics(campaign_id, options)`: for the journeys that started in each step of a window, how many were messaged, converted, finished and so on. `options` needs `:start` and `:end` (Unix seconds) and `:resolution` (`"hours"`, `"days"`, `"weeks"` or `"months"`); without them the call raises an `ArgumentError`.

Each call returns the parsed response, and other `options` keys are not sent.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  campaign = client.list_campaigns["campaigns"].first
  puts campaign["id"], campaign["name"]

  week_ago = Time.now.to_i - 7 * 86_400
  metrics = client.get_campaign_metrics(campaign["id"], version: "2", start: week_ago, end: Time.now.to_i, res: "days")
  puts metrics["metric"]["series"]

  journeys = client.get_campaign_journey_metrics(campaign["id"], start: week_ago, end: Time.now.to_i, resolution: "days")
  puts journeys["journey_metric"]["started"]

  page = client.get_campaign_messages(campaign["id"], limit: 10, type: "email")
  puts page["messages"].length, page["next"]
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

To change an action, `update_campaign_action(campaign_id, action_id, data)` and `update_campaign_action_language(campaign_id, action_id, language, data)` take a Hash of the fields to change, like `{ subject: "Welcome aboard", body: "..." }`, or `{ sending_state: "off" }` to stop sending it (`"automatic"`, `"draft"` or `"off"`). Only the fields you send change. Each returns the parsed response, `{ "action" => {...} }`.

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.list_campaigns`.

### Read one-time sends (newsletters)

You can look up your one-time sends (called newsletters in the API), their content variants, messages and metrics using the `APIClient`. Ids are the numeric ids of the newsletter and of its content variants, as an Integer or a String of digits. A newsletter has one content variant per language, and one per message of an A/B test. A `language` is a code like `"fr"`; an empty string means the default language.

* `list_newsletters(options = {})`: the newsletters in the workspace. `options` takes `:start` (the `next` cursor from the previous page), `:limit` (up to 100) and `:sort` (`"asc"` for chronological order, `"desc"` for the newest first). Stop when `next` is empty or `newsletters` is empty: a `:start` of `""` with a `:limit` returns the first page again, so following `next` loops forever.
* `get_newsletter(newsletter_id)`: one newsletter.
* `get_newsletter_contents(newsletter_id)`: the newsletter's content variants.
* `get_newsletter_content(newsletter_id, content_id)`: one content variant.
* `get_newsletter_language(newsletter_id, language)`: the variant in one language. The API answers 400 when there is no variant in that language.
* `get_newsletter_messages(newsletter_id, options = {})`: the messages the newsletter sent. Without `:start_ts` and `:end_ts` it returns every message of the newsletter. `options` takes `:start` (the `next` cursor from the previous page), `:limit`, `:metric`, `:start_ts`, `:end_ts` and `:get_tracked_responses`.
* `get_newsletter_metrics(newsletter_id, options = {})`: delivery metrics over time, oldest first. `options` takes `:period` (`"hours"`, `"days"`, `"weeks"` or `"months"`) and `:steps`.
* `get_newsletter_metrics_links(newsletter_id, options = {})`: link clicks over time. `options` takes `:period`, `:steps` and `:unique`, `true` to count each person's clicks once.
* `get_newsletter_content_metrics(newsletter_id, content_id, options = {})` and `get_newsletter_content_metrics_links(newsletter_id, content_id, options = {})`: delivery metrics and link clicks for one content variant. Both take `:period` and `:steps`; `get_newsletter_content_metrics_links` also takes `:unique`, like `get_newsletter_metrics_links`.

Each call returns the parsed response, and other `options` keys are not sent.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  newsletter = client.list_newsletters(limit: 10, sort: "desc")["newsletters"].first
  puts newsletter["id"], newsletter["name"]

  client.get_newsletter_contents(newsletter["id"])["contents"].each do |content|
    metrics = client.get_newsletter_content_metrics(newsletter["id"], content["id"], period: "days", steps: 7)
    puts content["name"], metrics["metric"]["series"]
  end

  page = client.get_newsletter_messages(newsletter["id"], limit: 10, metric: "delivered")
  puts page["messages"].length, page["next"]
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.list_newsletters`.

### Update one-time send variants, translations and A/B test groups

You can change the content of a one-time send (newsletter) before it's sent, add and remove its translations, and add A/B test groups using the `APIClient`. Ids are numeric, as an Integer or a String of digits, like for the reads above. A sent newsletter can't be changed.

* `update_newsletter_content(newsletter_id, content_id, data)`: change one content variant. `data` is a Hash of the fields to change, like `{ subject: "This week", body: "..." }`; only the fields you send change. Returns `{ "content" => {...} }`.
* `create_newsletter_language(newsletter_id, data)`: add a translation. `data` holds the new variant's `:language` and its content, like `{ language: "fr", subject: "...", body: "..." }`; send the content the newsletter's channel requires (an email needs `subject` and `body`), or the API answers 422. Returns `{ "newsletter" => {...} }`, with the new variant in `content_ids`.
* `update_newsletter_language(newsletter_id, language, data)`: change the variant in one language, like `update_newsletter_content`. An empty `language` updates the default language. Returns `{ "content" => {...} }`.
* `delete_newsletter_language(newsletter_id, language)`: remove a translation. The default language can't be removed, so `language` can't be empty. Returns `nil`.
* `get_newsletter_test_groups(newsletter_id)`: the newsletter's A/B test groups, with the content ids of each.
* `create_newsletter_test_group(newsletter_id)`: add an A/B test group, a copy of the current content. Returns `{ "newsletter" => {...} }`.
* `get_newsletter_test_group_language`, `create_newsletter_test_group_language`, `update_newsletter_test_group_language` and `delete_newsletter_test_group_language`: the same translation calls for one test group, with the `test_group_id` after the `newsletter_id`, like `get_newsletter_test_group_language(newsletter_id, test_group_id, language)`. A newsletter with more than one test group needs these instead of the calls without a test group.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  newsletter = client.create_newsletter_language(5, language: "fr", subject: "Cette semaine", body: "<p>Bonjour</p>")
  puts newsletter["newsletter"]["content_ids"]

  client.update_newsletter_language(5, "fr", subject: "Nouveau cette semaine")
  client.delete_newsletter_language(5, "fr")

  client.get_newsletter_test_groups(5)["test_groups"].each do |group|
    content = client.get_newsletter_test_group_language(5, group["id"], "")
    puts group["name"], content["content"]["subject"]
  end
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

### Create, send and schedule one-time sends

You can create a one-time send (newsletter), send it now or schedule it, and delete it using the `APIClient`. `send_newsletter` and `schedule_newsletter` deliver messages to real people, the newsletter's whole audience, and so does `create_newsletter` with `send_now` or `scheduled_at`. Try them in a test workspace first.

* `create_newsletter(data)`: create a newsletter. `data` is a Hash sent as given, like `{ name: "Weekly update", type: "email", recipients: {...}, subject: "...", body: "..." }`. `:name` is required. Set the audience with either `:recipients` (segment and attribute conditions) or `:recipient_file_url` (a CSV of recipients), not both; the audience can't change later. Without `send_now: true` or a future `:scheduled_at` it's created as a draft. Returns `{ "newsletter" => {...} }` with the new newsletter's `id`. With `trigger_mode: "api"` it creates a repeatable send instead (see [Trigger repeatable sends](#trigger-repeatable-sends)).
* `send_newsletter(newsletter_id, data = {})`: send a draft now. `data` takes optional send settings, like `{ rate_limit_email_rate: 1000, rate_limit_time_period: 3600 }` or `{ expires_after: 21600 }`. The API answers 400 when the newsletter was already sent. Returns `{ "newsletter" => {...} }`.
* `schedule_newsletter(newsletter_id, data)`: send a draft later, or move its scheduled time. `data` needs `:scheduled_at`, an Integer Unix timestamp in the future, and `:timezone`, like `"America/New_York"`; it also takes `:tz_match_enabled` (send at the same local time in each recipient's timezone), `:expires_after` and the rate limit settings. `scheduled_at: 0` deschedules it. Returns `{ "newsletter" => {...} }`.
* `delete_newsletter(newsletter_id)`: delete a newsletter with its content, settings and metrics. Returns `nil`.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  created = client.create_newsletter(
    name: "Weekly update",
    type: "email",
    recipients: { and: [{ or: [{ segment: { id: 7 } }] }] },
    subject: "This week",
    body: "<p>Here's what's new.</p>"
  )
  newsletter_id = created["newsletter"]["id"]

  # Sends to everyone in segment 7 at that time.
  scheduled = client.schedule_newsletter(newsletter_id, scheduled_at: Time.now.to_i + 3600, timezone: "America/New_York")
  puts scheduled["newsletter"]["send_state"]

  client.schedule_newsletter(newsletter_id, scheduled_at: 0)
  client.delete_newsletter(newsletter_id)
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

### Trigger repeatable sends

You can create a repeatable send (a "newsletter" in the API), activate it, trigger it and cancel its triggers using the `APIClient`.

Create it with `create_newsletter` and `trigger_mode: "api"` (the default, `"none"`, makes a one-time send). The API answers 400 for any other `trigger_mode` value. The response carries `trigger_mode` and `trigger_activated_at`, which is `nil` until you activate it.

A new repeatable send is not active. `activate_newsletter(newsletter_id)` activates it so you can trigger it. The repeatable send needs a valid channel, at least one template and a sender. The API answers 400 when it is already active, canceled, not created with `trigger_mode: "api"` or uses a setting repeatable sends do not support, and 402 when the workspace's Flex wallet cannot pay for it. It returns `{ "newsletter" => {...} }` with `trigger_activated_at`, a Unix timestamp in seconds.

```ruby
begin
  created = client.create_newsletter(
    name: "Roadrunner sightings",
    trigger_mode: "api",
    type: "email",
    recipients: { and: [{ or: [{ segment: { id: 7 } }] }] },
    subject: "{{trigger.headline}}",
    body: "<p>Fresh sightings.</p>",
    from_id: 2
  )
  newsletter_id = created["newsletter"]["id"]

  activated = client.activate_newsletter(newsletter_id)
  puts activated["newsletter"]["trigger_activated_at"]
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

The repeatable send must be active to trigger: the API answers 400 when it is not, or when it is paused. A trigger sends to real people, so try it in a test workspace first.

Create a `TriggerNewsletterRequest` with the repeatable send's numeric `newsletter_id` and pass it to `trigger_newsletter`. It returns `{ "id" => ... }`, the trigger id. Use at most one audience field:

- `recipients`: a hash of conditions, like `{ and: [{ segment: { id: 3 } }] }`
- `ids`, `emails` or `phones`: an array of up to 10,000 people who already exist (phone numbers match the `phone` attribute; include the country code)
- `per_user_data`: an array of hashes, each with an `id`, `email` or `phone` key and a `data` key for that person's message
- `data_file_url`: the URL of a JSON Lines file of such objects

With none of them, the trigger goes to the people who match the conditions set on the repeatable send; the API refuses it when the repeatable send has no conditions. These options are sent as given:

- `data`: a hash referenced in the message as `{{trigger.<property>}}`, up to 50KB by default
- `scheduled_at`: a Unix timestamp in seconds. Omit it or pass `0` to send now. The API refuses a time more than 5 minutes in the past.
- `expires_after`: a number of seconds, up to 30 days. Omit it or pass `0` to use the repeatable send's expiry.
- `rate_limit`: a hash like `{ rate: 1000, period: "hour" }` with an optional `spread`. Omit it or pass `nil` to use the repeatable send's rate limit.
- `filter`: conditions that keep only the people who also match them. It needs `recipients`, a non-empty list or `data_file_url`.
- `id_ignore_missing`, `email_ignore_missing`, `phone_ignore_missing`: skip an identifier that matches no person instead of failing the trigger
- `email_add_duplicates`, `phone_add_duplicates`: send to every person who holds an address or number instead of failing the trigger

Any other key raises `ArgumentError`. A repeatable send on the **Daily ramp** rate limit refuses every trigger with a 422. By default the workspace can send 1 trigger request every 10 seconds, shared with broadcast triggers, and each repeatable send can have up to 5 unfinished triggers; past either limit the API answers 429.

To cancel a trigger, pass the repeatable send's id and the trigger id to `cancel_newsletter_trigger(newsletter_id, trigger_id)`. It returns `{ "id" => ..., "cancelled_at" => ... }`. A trigger that has not started never sends, and one that is sending with a rate limit stops at its next batch. The API answers 409 when the trigger already ended or expired, or is sending without a rate limit.

```ruby
request = Customerio::TriggerNewsletterRequest.new(
  newsletter_id: 3,
  ids: ["id1", "id4"],
  id_ignore_missing: true,
  data: { headline: "Roadrunner spotted in Albuquerque!" },
  scheduled_at: Time.now.to_i + 3600,
)

begin
  trigger = client.trigger_newsletter(request)
  canceled = client.cancel_newsletter_trigger(3, trigger["id"])
  puts canceled["cancelled_at"]
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

### Read collections

You can read your collections, tables of data like a product catalog that your messages can use, with the `APIClient`. A `collection_id` is the collection's numeric id, as an Integer or a String of digits. Source and write ids are Strings.

* `list_collections`: the collections in the workspace, each with its `id`, `name`, `schema` and row count. `collections` is `nil` when there are none.
* `get_collection(collection_id)`: one collection, without its rows.
* `get_collection_content(collection_id, options = {})`: the collection's rows. Without `options` it reads the whole collection, which the API answers as JSON Lines (one row per line); this call returns those rows as an Array of Hashes, `[]` when there are none. The API answers 400 when a collection is too large to read whole. `options` takes `:limit` (rows per page, up to 1000) and `:cursor` (the `next_cursor` from the previous page) to read one page, or `:keys`, an Array of the keys of the rows to read, when the collection has a key field. Both return `{ "rows" => [...], "next_cursor" => "..." }`, without `next_cursor` on the last page.
* `get_collection_write(collection_id, write_id)`: the result of a write to the collection, kept for 24 hours.
* `get_collection_sync(collection_id)`: the collection's sync from a collection source, with the last file loaded and the last error. The API answers 404 when the collection has no sync.
* `get_collection_sync_rejects(collection_id, options = {})`: the rows of synced files that couldn't be loaded. `options` takes `:limit` (up to 1000) and `:cursor`.
* `list_collection_sources` and `get_collection_source(source_id)`: the cloud storage buckets connected as collection sources, without their credentials.

Each call returns the parsed response unless it says otherwise, and other `options` keys are not sent.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  collection = client.list_collections["collections"].find { |c| c["name"] == "products" }

  # A small collection, read whole: an Array of rows.
  client.get_collection_content(collection["id"]).each { |row| puts row["sku"] }

  # Any collection, a page at a time.
  cursor = nil
  loop do
    page = client.get_collection_content(collection["id"], limit: 500, cursor: cursor)
    page["rows"].each { |row| puts row["sku"] }
    cursor = page["next_cursor"]
    break if cursor.nil?
  end

  # Rows by key, when the collection has a key field.
  puts client.get_collection_content(collection["id"], keys: ["A-100", "A-101"])["rows"]
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.list_collections`.

### Create and write collections

You can create, change and delete collections, write rows by key, and load rows from files in your cloud storage using the `APIClient`. These calls change data your messages use, so try them in a test workspace first. A collection sent in a request can be up to 10 MB.

* `create_collection(collection)`: create a collection. `collection` is a Hash sent as given, like `{ name: "products", data: [...], key_field: "sku" }`. `:name` is required. Send the rows as `:data` (an Array of Hashes) or as a `:url` of a CSV or JSON file, not both. `:key_field` names the field that holds each row's unique key, needed to write, delete or read rows by key; `:delete_field` names a field that marks a row for deletion. Returns `{ "collection" => {...} }` with the new collection's `id`.
* `update_collection(collection_id, updates)`: rename a collection (`:name`), replace all its rows (`:data` or `:url`), or change its `:key_field` or `:delete_field` (an empty String removes either). A change to either field is queued: the API answers 202 with `{ "collection" => {...}, "write" => {...} }`, and `get_collection_write` reads its result.
* `update_collection_content(collection_id, content)`: replace all of a collection's rows with `content`, an Array of Hashes. Include every row you want to keep. A replace that doesn't finish in time is queued: the API answers 202 with `{ "collection" => {...}, "write" => {...} }`, and `get_collection_write` reads its result.
* `submit_collection_write(collection_id, write)`: add, update or delete rows by key without replacing the rest; the collection needs a key field. `write` takes `:data`, a `:url`, or a file in a collection source as `:source_id` and `:path`. A row that sets the delete field to `true` deletes the row with its key. The API queues the write and returns `{ "write" => { "id" => ..., "state" => "queued" } }`.
* `delete_collection(collection_id)`: delete a collection and its rows. The API answers 422 while an automation or broadcast queries it. Returns `nil`.
* `create_collection_source(source)`: connect an S3, Cloud Storage or Azure bucket. `source` takes `:name` (required), `:provider` (`"s3"`, `"gcs"` or `"azure"`), `:bucket`, `:prefix`, `:region` (S3) and `:credentials`. The API reads the bucket before saving the source, and never returns the credentials.
* `check_collection_source(source_id)`: check that a source can still read its bucket. Returns `{ "readable" => true }`, or raises on a 422.
* `delete_collection_source(source_id)`: disconnect a bucket. Returns `nil`.
* `set_collection_sync(collection_id, sync)`: load each new or changed file in a folder of a source into the collection, by key. `sync` takes `:source_id` (required), `:prefix` (the folder) and `:poll_hours` (1 to 24, default 1). Sending it again replaces the sync.
* `poll_collection_sync(collection_id)`: check the sync's folder now instead of at the next scheduled check. The API answers 202 without waiting; `get_collection_sync` shows the result.
* `delete_collection_sync(collection_id)`: stop the sync and delete its rejected rows; loaded rows stay. Returns `nil`.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  created = client.create_collection(
    name: "products",
    data: [{ sku: "A-100", price: 19 }, { sku: "A-101", price: 24 }],
    key_field: "sku",
    delete_field: "deleted"
  )
  collection_id = created["collection"]["id"]

  # Change one row and delete another, then check the result.
  queued = client.submit_collection_write(collection_id, data: [{ sku: "A-100", price: 21 }, { sku: "A-101", deleted: true }])
  puts client.get_collection_write(collection_id, queued["write"]["id"])["write"]["state"]

  client.delete_collection(collection_id)
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.create_collection(name: "products")`.

### Manage assets

The asset library holds the images and PDFs your messages use, in folders. You can list, upload, rename, move and delete files and folders using the `APIClient`. Files and folders have numeric ids; a `parent_folder_id` of 0, or none, is the root.

* `list_assets(options)` and `list_asset_folders(options)`: list files or folders, as `{ "assets" => [...], "meta" => {...} }` or `{ "folders" => [...], "meta" => {...} }`. `options` takes `:parent_folder_id`, `:direct_descendants_only` (`true` for only what is directly in that folder, `false` for its whole subtree), `:page` (from 1) and `:limit` (1 to 10000, default 1000). The `meta` has the `pagination` (`page`, `limit`, `total`) and the filters used.
* `get_asset(asset_id)` and `get_asset_folder(folder_id)`: one file, as `{ "asset" => {...} }` with its `path` (the URL it is served from) and `size`, or one folder, as `{ "folder" => {...} }`.
* `create_asset(file)`: upload a file as multipart/form-data. `file` takes `:data` (the bytes as a String, or an IO, read in binary mode from its current position), `:filename` (required), `:content_type` (taken from the filename extension when left out), `:name` (the filename when left out) and `:parent_folder_id`. The API takes BMP, JPEG, PNG and GIF images and PDFs up to 2 MB, images up to 4096px on each side. Returns `{ "asset" => {...} }`.
* `create_asset_folder(folder)`: create a folder, like `{ name: "Banners", parent_folder_id: 12 }`. The name must be unique in its parent folder. Returns `{ "folder" => {...} }`.
* `update_asset(asset_id, updates)` and `update_asset_folder(folder_id, updates)`: rename (`:name`) or move (`:parent_folder_id`, `nil` for the root) a file or folder. A file's contents can't be changed. Returns `nil`.
* `delete_asset(asset_id)` and `delete_asset_folder(folder_id)`: delete a file, or an empty folder. Returns `nil`.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  folder = client.create_asset_folder(name: "Banners")["folder"]
  asset = client.create_asset(
    data: File.binread("spring-sale.png"),
    filename: "spring-sale.png",
    parent_folder_id: folder["id"]
  )["asset"]
  puts asset["path"]

  client.update_asset(asset["id"], name: "Spring sale")
  client.list_assets(parent_folder_id: folder["id"])["assets"].each { |file| puts file["name"] }

  client.delete_asset(asset["id"])
  client.delete_asset_folder(folder["id"])
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.list_assets`.

### Read sender identities

Sender identities are who your messages are "from": an email address, or a phone number for SMS. You can read them using the `APIClient`. A `sender_id` is a sender's numeric `id`.

* `list_sender_identities(options = {})`: the senders in the workspace, as `{ "sender_identities" => [...], "next" => "..." }`. Every `options` key is optional: `:start` (the `next` cursor from the previous page), `:limit` (up to 100), `:sort` (`"asc"` or `"desc"`) and `:hidden` (`true` lists only hidden senders, `false` only visible ones; left out, both are listed). Stop paging when `next` or `sender_identities` is empty.
* `get_sender_identity(sender_id)`: one sender, as `{ "sender_identity" => {...} }`, with its `name`, `email`, `phone`, `address`, `template_type`, `auto_generated` and `hidden`.
* `get_sender_identity_used_by(sender_id)`: the messages that use a sender as their from or reply-to address, as `{ "campaigns" => [...], "sent_newsletters" => [...], "draft_newsletters" => [...] }`. `campaigns` holds one id per campaign (automation) message, not campaign ids; `sent_newsletters` and `draft_newsletters` hold the content ids (a newsletter's `content_ids`) of the variants of sent one-time sends and of drafts. A list is `nil` when nothing of that kind uses the sender. The API answers 404 (`Customerio::InvalidResponse`) both for a sender that doesn't exist and for one that no campaign or one-time send message uses.

Other `options` keys are not sent.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  page = client.list_sender_identities(limit: 50, hidden: false)
  page["sender_identities"].each { |sender| puts sender["address"] }

  sender_id = page["sender_identities"].first["id"]
  puts client.get_sender_identity(sender_id)["sender_identity"]["name"]
  puts Array(client.get_sender_identity_used_by(sender_id)["campaigns"]).length
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.list_sender_identities`.

### Read the subscription center

You can read your subscription center's topics and channels, and get a link to a person's standalone subscription center page, using the `APIClient`.

* `list_subscription_topics`: the topics people can opt in to or out of, as `{ "topics" => [...] }`, each with `id`, `identifier` (`topic_<id>`), `name`, `description` and `subscribed_by_default`.
* `list_subscription_channels`: the delivery channels people can subscribe to or unsubscribe from, as `{ "channels" => [...] }`, each with `id`, `type` (such as `email`, `twilio` for SMS, `push` or `web_push`), `name`, `description` and `subscribed_by_default`.
* `get_subscription_center_token(customer_id)`: a signed link to the person's subscription center page, as `{ "token" => "...", "url" => "..." }`, valid for 24 hours; `url` is the link, ready to use.

Both lists are empty when the workspace has no topics or no channel options. `get_subscription_center_token` takes the person's id or their `cio_id` without a `cio_` prefix. The API doesn't look people up by email address or by a `cio_`-prefixed `cio_id`; those, and an id that matches nobody, answer 400 (`Customerio::InvalidResponse`). A missing `customer_id` raises `ArgumentError` before anything is sent.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  client.list_subscription_topics["topics"].each { |topic| puts topic["identifier"], topic["name"] }
  client.list_subscription_channels["channels"].each { |channel| puts channel["type"], channel["name"] }

  # A link to person 5's subscription center, valid for 24 hours.
  puts client.get_subscription_center_token("5")["url"]
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.list_subscription_topics`.

### List Customer.io's IP addresses

The `APIClient` lists the IP addresses Customer.io sends from, for allowlisting.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  client.list_ip_addresses["ip_addresses"].each { |address| puts address }
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

`list_ip_addresses` returns `{ "ip_addresses" => [...] }`, each item an IP address as a plain string, such as `"35.188.196.183"`. It takes no parameters. With the one-key client, the same call is on `cio.api_client`.

### Manage ESP suppressions

The email service provider (ESP) suppresses addresses that bounce or report your email as spam. You can look these up, and suppress or un-suppress an address, using the `APIClient`. A `suppression_type` is `"bounces"`, `"spam_reports"`, `"blocks"` or `"invalid_emails"`; only `bounces` and `spam_reports` hold addresses, and only they can be written.

* `search_suppression(email)`: whether, and why, the address is suppressed, checking the bounces and spam reports on all of your sending domains, as `{ "category" => "bounces", "suppressions" => [...] }`. When the address isn't suppressed, `suppressions` is `nil` and there is no `category`.
* `list_suppressions(suppression_type, options = {})`: the addresses suppressed for one reason, as `{ "category" => ..., "suppressions" => [...] }`. Every `options` key is optional: `:limit` (up to 1000, 100 by default), `:offset` (the number of addresses to skip) and `:domain` (one sending domain, like `"mail.example.com"`). `suppressions` is `nil`, with no `category`, when no addresses match, and always for `blocks` and `invalid_emails`.
* `list_domain_suppressions(domain_name, suppression_type, options = {})`: one page of the addresses suppressed for one reason on one sending domain, as `{ "category" => ..., "suppressions" => [...], "next" => "..." }`; faster than `list_suppressions` for a large list. `suppression_type` is `"bounces"` or `"spam_reports"`. Every `options` key is optional: `:limit` (up to 1000, 100 by default), `:email` (only this address; the page holds at most one suppression) and `:start` (the `next` value of the previous page). The list ends with a page that has no suppressions, and no `category` or `next`. The API answers 400 (`Customerio::InvalidResponse`) for another type and 404 for a domain that isn't one of your sending domains.
* `create_suppression(suppression_type, email)`: suppresses the address at the ESP, on every sending domain, and returns `{}`. The address is suppressed only at the ESP, not in Customer.io: the person stays in your workspace, but the ESP blocks email to the address.
* `delete_suppression(suppression_type, email)`: removes the address from that list and returns `nil`. Removing an address that isn't on the list succeeds.

Each suppression has `created` (when the ESP suppressed the address, in Unix seconds), `email`, `reason` and `status` (normally `"550"`); `reason` and `status` are empty for a spam report. The writes take `"bounces"` or `"spam_reports"`; the API answers 400 (`Customerio::InvalidResponse`) for another type. Other `options` keys are not sent, and a missing argument raises `ArgumentError` before anything is sent.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  result = client.search_suppression("bounced.person@example.com")
  puts result["category"] if result["suppressions"]

  # Page through the bounces on one sending domain.
  page = client.list_domain_suppressions("mail.example.com", "bounces", limit: 500)
  loop do
    page["suppressions"].each { |suppression| puts suppression["email"] }
    break if page["next"].to_s.empty?

    page = client.list_domain_suppressions("mail.example.com", "bounces", limit: 500, start: page["next"])
  end

  client.create_suppression("bounces", "person@example.com")
  client.delete_suppression("bounces", "person@example.com")
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.search_suppression`.

### Describe attributes and events in the data index

The `APIClient` adds attributes and events to your workspace's data index, or updates the ones it has, with a description of what each means. Descriptions help Customer.io's AI tools understand your data. These calls describe your data; to set attributes on people or send events, use the Track or Pipelines API.

* `batch_update_attributes(attributes)` takes an Array of Hashes with `name` (required), `description` (optional, up to 255 characters) and `privacy_level` (optional: `0` not sensitive, `1` sensitive). Only accounts with sensitive attributes, a Premium plan feature, can set `privacy_level`; for other accounts the API refuses it.
* `batch_update_events(events)` takes an Array of Hashes with `name` (required) and `description` (optional, up to 255 characters).

Each call takes 1 to 100 items, sent as given, adds the names the data index doesn't have yet and updates the ones it has, and returns `nil` (the API answers 204 No Content). A new attribute or event shows in the Data Index once a person has the attribute or performs the event. The API answers 422 (`Customerio::InvalidResponse`) for more than 100 items, an item without a `name`, a `description` over 255 characters or a refused `privacy_level`. An Array that is empty or holds something other than Hashes raises `ArgumentError` before anything is sent.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  client.batch_update_attributes([{ name: "plan", description: "The person's plan." }])
  client.batch_update_events([{ name: "purchase_completed", description: "A paid order." }])
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.batch_update_events`.

### List the workspaces in your account

The `APIClient` lists the workspaces in your account, not only the one your API key belongs to, with each workspace's counts.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  client.list_workspaces["workspaces"].each do |workspace|
    puts workspace["name"], workspace["messages_sent"]
  end
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

`list_workspaces` returns `{ "workspaces" => [...] }`. Each workspace has its `id`, `name`, `messages_sent` (messages sent via any channel in the current billing period), `billable_messages_sent` (emails sent that count toward billing in the current billing period), `people`, `object_types` and `objects` (the current counts of people profiles, object types and object profiles in the workspace). Customer.io caches these counts, so they can be up to two hours old. It takes no parameters. With the one-key client, the same call is on `cio.api_client`.

### Read audit logs

The `APIClient` reads the audit log of the workspace your key belongs to, like changes to automations, segments and imports, and, with an audit log key, the account-wide audit log.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  options = { object_type: "Segment", action: "created", limit: 50 }
  page = client.list_audit_logs(options)
  loop do
    page["data"].each { |entry| puts entry["id"], entry["object_id"], entry["action"] }
    break if page["pagination"]["next_cursor"].zero?

    page = client.list_audit_logs(options.merge(cursor: page["pagination"]["next_cursor"]))
  end

  entry = client.get_audit_log(1234)["data"]
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

`list_audit_logs(options = {})` returns a page, newest first: `{ "data" => [...], "users" => [...], "pagination" => { "limit" => ..., "sort_order" => ..., "next_cursor" => ... } }`, with `service_accounts` too when a service account is named. Pass `next_cursor` as `:cursor` to get the next page; it is `0` on the last page, which can still hold entries. Every `options` key is optional: `:limit` (up to 100, 20 by default), `:sort_order` (`"desc"` by default; `"asc"` with `:cursor` set to the last `id` you received polls for new entries), `:cursor`, `:user_id`, `:service_account_id`, `:ip_addr` (a prefix), `:start_time` and `:end_time` (RFC 3339 strings, like `"2026-11-01T00:00:00Z"`; `Time#iso8601` gives one), `:object_type` (like `"Segment"`), `:object_id` (needs `:object_type`), `:action` (`"created"`, `"updated"` or `"deleted"`) and `:attribute_name` (both need `:object_type` or `:object_id`), and `:campaign_id` (needs `object_type: "CampaignAction"`) and `:campaign_type` (`"triggered_broadcast"` or `"exclude_triggered_broadcast"`, needs `object_type: "Campaign"`). Other keys are not sent, nor are `nil` values. On large workspaces, filter by `:object_type` and page with `:cursor` rather than raising `:limit`. The API answers 400 (`Customerio::InvalidResponse`) for an invalid parameter, like a `:start_time` that isn't in RFC 3339 format. `get_audit_log(audit_log_id)` returns `{ "data" => {...} }`, one entry; for an update it includes the fields that changed in `changed_from` and `changed_to`. Results cover the audit log history your plan includes.

`list_account_audit_logs(options = {})` and `get_account_audit_log(audit_log_id)` read the account-wide audit log: sign-ins and failed sign-ins, team members, roles, API keys, and single sign-on (SSO) settings. They take the same options, without `:campaign_id` and `:campaign_type`, and return the same shapes. They need an [audit log key](https://docs.customer.io/accounts/audit-logs/#get-audit-logs-through-the-api), which works only while the team member who created it is an account admin; other App API keys get a 403, raised as `Customerio::InvalidResponse`. An `audit_log_id` that isn't a whole number raises `ArgumentError` before anything is sent. With the one-key client, all four calls are on `cio.api_client`, like `cio.api_client.list_audit_logs`.

### Live notifications

The `APIClient` starts, updates and ends iOS Live Activities and Android live notifications, and checks their status. `start_live_notification` returns the `instance_id` the other calls take. Send the complete `content_state` on every call: partial updates aren't supported.

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

begin
  instance_id = client.start_live_notification(
    identifiers: { id: "user_123" },
    notification_type: "io.customer.livenotifications.segments",
    attributes: { header: "Order 1001" },
    content_state: { status: "Packed", segmentsTotal: 4, segmentsComplete: 1 },
    platform: "ios",
    push_payload: { alert: { title: "Order 1001", body: "Your order is packed" } }
  )["instance_id"]

  client.update_live_notification(
    instance_id: instance_id,
    content_state: { status: "Out for delivery", segmentsTotal: 4, segmentsComplete: 3 }
  )

  client.end_live_notification(
    instance_id: instance_id,
    content_state: { status: "Delivered", segmentsTotal: 4, segmentsComplete: 4 }
  )

  puts client.get_live_notification(instance_id)["state"]
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

* `start_live_notification(request)` starts an activity for a person who already exists and returns `{ "instance_id" => ... }`. `request` is a Hash sent as given, with Symbol or String keys: `identifiers` (exactly one of `id`, `email`, `phone` or `cio_id`, the person's `cio_id` without the `cio_` prefix; `internal`, its old name, still works), `notification_type` (the reverse-DNS activity type your app registered with the SDK), `attributes` (static fields, at least one) and `content_state` (the initial dynamic content, at least one field) are required; `instance_id`, `device_id`, `platform` (`"ios"` or `"android"`), `app_identifier` (a bundle ID or package name, when your workspace has multiple apps), `push_payload` (`{ alert: { title:, body:, sound: } }`, required for iOS), `deep_link`, `expiration` and `stale_date` are optional. `expiration` is a Unix timestamp in seconds, at most 8 hours from now, for when Customer.io marks the activity `expired` and stops sending updates or ends for it; it doesn't change or remove anything on the person's phone. Left out, `0` or a time in the past, the activity expires 8 hours after it starts. `stale_date` is a Unix timestamp in seconds for when the content goes out of date on an iPhone, like when a delivery should have arrived: it must be in the future and at most 8 hours away, and at about that time iOS tells your app's widget, which chooses what to show. Set it at least a few minutes ahead, because an iPhone doesn't show an activity that arrives after its `stale_date`. Android ignores `stale_date`. `instance_id` is your own ID for the activity, a ULID you generated in the last 24 hours (use a new one for each person and each activity): a start repeated with the same `instance_id` answers 200 with that ID and doesn't start a second activity, even if the first start failed, so you can safely retry a start you got no response to, and one you already used for another person or another `notification_type` answers 409. Without it, Customer.io generates one. On iOS this is a push-to-start, which requires iOS 17.2 or later; on Android the SDK renders an FCM data message.
* `update_live_notification(request)` pushes a new `content_state` to a running activity; `instance_id` and `content_state` are required, and `attributes`, `push_payload`, `deep_link` and `stale_date` are optional; an alert in `push_payload` needs both its `title` and `body`. `stale_date` is a Unix timestamp in seconds, at most 8 hours from now, for when the new content goes out of date on an iPhone; a time that has already passed makes it out of date as soon as it arrives. An update without `stale_date` clears the earlier one, so send it with every update. Android ignores `stale_date`.
* `end_live_notification(request)` ends a running activity; `instance_id` is required, and a final `content_state` (the default is the last one you sent), `attributes`, `push_payload`, `deep_link` and `dismissal_date` are optional. On iPhone the final content can stay on the Lock Screen for up to 4 hours: `dismissal_date` is a Unix timestamp in seconds, at most 4 hours from now, for when iOS removes it (`0` or a time in the past removes it right away; without it, iOS decides). Android ignores `dismissal_date`.
* `get_live_notification(instance_id)` returns the activity's `state` (`"active"`, `"ended"`, `"expired"` or `"failed"`, with `failure_reason`), its `notification_type` and `platform`, its `started_at`, `ended_at` and `expires_at` timestamps, and its `last_delivery` (`{ "id" => ..., "operation" => ..., "status" => ..., "source" => ..., "created_at" => ... }` or `nil`). A recently started activity can answer 404 until it's processed.

The API answers 400 (`Customerio::InvalidResponse`) for a malformed request, like a missing required field, a `cio_`-prefixed `internal` identifier, an `instance_id` that isn't a valid ULID, a `stale_date` that is negative or more than 8 hours from now (on a start, also one that isn't in the future) or a `dismissal_date` that is negative or more than 4 hours from now, and 404 for a person who doesn't exist. A `request` or `identifiers` that aren't a Hash, a missing `notification_type` on a start, or a missing `instance_id` raises `ArgumentError` before anything is sent. With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.get_live_notification`.

### Import data from a CSV

You can start a CSV import and read its result using the `APIClient`. Create a `CreateImportRequest` containing:

* `name`: a name for the import.
* `data_file_url`: the public URL of your CSV file.
* `type`: what the file holds: `people`, `event`, `object`, `relationship`, `device` or `geoset`.
* `identifier`: the column that identifies each person, `id` or `email`. Every type except `object` and `geoset` needs it.
* `description`: optional notes about the import.
* `geoset_id` (`geoset` imports only): the ID of the geofence set to import geofences into, as a string. The set must already exist in your workspace.
* `geoset_mode` (`geoset` imports only, optional): `merge` (the default) adds new geofences and updates existing ones; `replace` replaces all the geofences already in the set with the ones you import.

Use `create_import` to start the import, then `get_import` with the returned `id` to check on it. This example adds push tokens to people who already exist:

```ruby
require "customerio"

client = Customerio::APIClient.new("your API key", region: Customerio::Regions::US)

request = Customerio::CreateImportRequest.new(
  name: "Push tokens",
  data_file_url: "https://example.com/devices.csv",
  type: "device",
  identifier: "id",
)

begin
  import = client.create_import(request)["import"]
  puts import["id"], import["state"]

  import = client.get_import(import["id"])["import"]
  puts import["state"], import["rows_imported"], import["error_download_url"]
rescue Customerio::InvalidResponse => e
  puts e.code, e.message
end
```

A `device` file needs these columns:

* `id` or `email`, matching the `identifier` you set
* `token`: the device's push token
* `platform`: `ios` or `android`
* `last_used` (optional): when the device was last used, in unix seconds

Any other column is saved as a device attribute.

A device import only adds devices to people who already exist. It skips rows for people it can't find and tokens that repeat for another person. The skipped rows and the reason for each are in the file at `error_download_url`, which can be set even when the import succeeds. To get the file, send a GET request to `error_download_url` with your app key as a Bearer token. The answer is JSON like `{"url": "..."}`, where `url` is a temporary link to the CSV.

A `geoset` import reads a CSV, GeoJSON or GeoJSONL file of geofences. Customer.io doesn't check the set when it accepts the request: an import whose `geoset_id` doesn't match a set is accepted and fails afterward, so check its `state` with `get_import`:

```ruby
request = Customerio::CreateImportRequest.new(
  name: "Store geofences",
  data_file_url: "https://example.com/stores.geojson",
  type: "geoset",
  geoset_id: "12",
  geoset_mode: "merge",
)
import = client.create_import(request)["import"]
```

With the one-key client, these calls are on `cio.api_client`, like `cio.api_client.create_import(request)`.

### Send data to the Pipelines API

`Customerio::PipelinesClient` sends Segment-compatible identify, track, page, screen, group and alias calls to the [Pipelines API](https://docs.customer.io/integrations/api/cdp/), one per request or several in a batch. It sends one HTTP request per call, with no queue or background flush.

Create it with the secret key (`sk_…`) that Customer.io creates when you [set up the Customer.io API integration](https://docs.customer.io/integrations/data-in/connections/http-api/). A key created without a source is refused by the Pipelines API until you [attach a source](https://docs.customer.io/accounts/settings/managing-credentials/#associate-an-existing-key-with-an-integration-source). The region comes from the key, and `Customerio::Regions::US` or `Customerio::Regions::EU` disagreeing with it raises `ArgumentError`. A legacy Pipelines source write key also works; it defaults to `Customerio::Regions::US` unless you pass `region:`.

```ruby
cdp = Customerio::PipelinesClient.new(ENV["CIO_API_KEY"])

# A legacy write key, in the EU
cdp = Customerio::PipelinesClient.new("YOUR WRITE KEY", region: Customerio::Regions::EU)
```

Options:

* `region`: `Customerio::Regions::US` or `Customerio::Regions::EU`. A custom `Customerio::Regions::Region` needs `url`.
* `url`: overrides the region's host (`https://cdp.customer.io` or `https://cdp-eu.customer.io`), like a proxy. With a `pk_` or `sk_` key it must start with `https://`.
* `strict_mode`: when `true`, sends `X-Strict-Mode: 1` so the API validates each call and answers with an HTTP error instead of accepting and dropping a bad one.
* `default_context`: a Hash merged under every call's `context`, like `{ ip: "203.0.113.1", locale: "en-US" }`. The call's own `context` wins.
* `timeout`: HTTP timeout in seconds. Defaults to 10.

Payloads are Hashes with the API's camelCase field names (`userId`, `anonymousId`, `groupId`, `previousId`, `messageId`), unlike the rest of this gem. Each call gets a `messageId` (a UUID), a `timestamp` (now, in ISO 8601) and `context.library` when you leave them out; values you pass win, so you can set your own `messageId` or backfill with a past `timestamp`. A Time, DateTime or Date `timestamp` is sent as ISO 8601 in UTC, a Date as midnight UTC.

* `identify(payload)`: add or update a person and their `traits`. Needs `userId` or `anonymousId`.
* `track(payload)`: record an `event` for a person, or for the group `groupId`, with optional `properties`. Needs `userId`, `anonymousId` or `groupId`, and `event`.
* `page(payload)` and `screen(payload)`: record a page or screen view, with optional `name`, `category` and `properties`. Need `userId` or `anonymousId`.
* `group(payload)`: send the group or object `groupId` with optional `traits`, and associate the person `userId` or `anonymousId` with it when one is given. Needs `groupId`.
* `alias(payload)`: merge the identity `previousId` into `userId` or `anonymousId`. Needs `userId` or `anonymousId`, and `previousId`.
* `batch(items)`: send up to 500KB of calls in one request. Each item is a payload with a `type` of `"identify"`, `"track"`, `"page"`, `"screen"`, `"group"` or `"alias"`, and needs the same fields as that call. An item that doesn't raises `ArgumentError` naming its index, like `items[2]: groupId is required`, before anything is sent.

Each method returns the parsed JSON response and raises `Customerio::InvalidResponse` on a non-2xx answer.

```ruby
cdp.identify(userId: "42", traits: { email: "customer@example.com", plan: "pro" })
cdp.track(userId: "42", event: "Order Completed", properties: { price: 23.45 })
cdp.group(userId: "42", groupId: "acme-co", traits: { plan: "enterprise" })
cdp.alias(userId: "42", previousId: "anon-abc-123")

cdp.batch([
  { type: "identify", userId: "42", traits: { plan: "pro" } },
  { type: "track", userId: "42", event: "Subscribed", properties: { plan: "pro" } }
])
```

## Contributing

1. Fork it
2. Clone your fork (`git clone git@github.com:MY_USERNAME/customerio-ruby.git && cd customerio-ruby`)
3. Create your feature branch (`git checkout -b my-new-feature`)
4. Install dependencies (`bundle install`)
5. Run the test and lint suite (`bundle exec rake`)
6. Commit your changes (`git commit -am 'Added some feature'`)
7. Push to the branch (`git push origin my-new-feature`)
8. Create new Pull Request
