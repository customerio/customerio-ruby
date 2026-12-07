# Changelog

## [6.6.0](https://github.com/customerio/customerio-ruby/compare/v6.5.0...v6.6.0) (2026-12-07)


### Features

* **api:** add campaign action updates and broadcast trigger status, errors and cancel ([#186](https://github.com/customerio/customerio-ruby/issues/186)) ([aeeb9a0](https://github.com/customerio/customerio-ruby/commit/aeeb9a0a0b7b9d29693edbba657b8e0905788419))
* **api:** add campaign list, lookup, metrics and message requests ([#185](https://github.com/customerio/customerio-ruby/issues/185)) ([9bd4b69](https://github.com/customerio/customerio-ruby/commit/9bd4b69b0fb1c8f385061a60ea2aadbb6baebe1a))
* **api:** add one-time send (newsletter) reads ([#187](https://github.com/customerio/customerio-ruby/issues/187)) ([48d5dc6](https://github.com/customerio/customerio-ruby/commit/48d5dc670523b0a68054adaf49999a0bd68a3a5e))
* **api:** add reporting webhook list, get, create, update and delete requests ([#184](https://github.com/customerio/customerio-ruby/issues/184)) ([71a1627](https://github.com/customerio/customerio-ruby/commit/71a16273c3e5e7bf5c029ff2e06f06dfb108f0b0))
* **api:** add snippet list, create, update and delete requests ([#183](https://github.com/customerio/customerio-ruby/issues/183)) ([e78b9f7](https://github.com/customerio/customerio-ruby/commit/e78b9f725918c93aee86f337460303337266ff0a))
* **api:** add workspace activity list request ([#181](https://github.com/customerio/customerio-ruby/issues/181)) ([f706cb8](https://github.com/customerio/customerio-ruby/commit/f706cb86519d9ea1c998e340c29b914a5c9ad539))
* **api:** add workspace message list and lookup requests ([#182](https://github.com/customerio/customerio-ruby/issues/182)) ([f02bcab](https://github.com/customerio/customerio-ruby/commit/f02bcabd052330884faf65f395db4de4b8fb8cea))


### Bug Fixes

* **broadcasts:** correct the trigger filter spec, expiry comment and readme schedule example ([#180](https://github.com/customerio/customerio-ruby/issues/180)) ([9a60faa](https://github.com/customerio/customerio-ruby/commit/9a60faa07b2ef86f2422f1be360df77fb7824315))

## [6.5.0](https://github.com/customerio/customerio-ruby/compare/v6.4.0...v6.5.0) (2026-12-04)


### Features

* **api:** add export list, get, download and create requests ([#176](https://github.com/customerio/customerio-ruby/issues/176)) ([9090c7e](https://github.com/customerio/customerio-ruby/commit/9090c7e321cd547cd0c0ca716a96f05772d1f19e))
* **api:** add object type, search, attribute and relationship requests ([#177](https://github.com/customerio/customerio-ruby/issues/177)) ([79d6998](https://github.com/customerio/customerio-ruby/commit/79d699883e357263fde9721274ebd5d4a5c1109d))
* **api:** add segment membership, usage, create and delete requests ([#175](https://github.com/customerio/customerio-ruby/issues/175)) ([92fb369](https://github.com/customerio/customerio-ruby/commit/92fb3692d5c93478eeaaccd687021bf3c67f8428))
* **broadcasts:** send schedule, expiry, rate limit and filter on broadcast triggers ([#171](https://github.com/customerio/customerio-ruby/issues/171)) ([5e61504](https://github.com/customerio/customerio-ruby/commit/5e615042feb04e190653f41b54e1508d273b1299))
* **customers:** add customer lookups to APIClient ([#167](https://github.com/customerio/customerio-ruby/issues/167)) ([02589db](https://github.com/customerio/customerio-ruby/commit/02589dbedac38211e707e3c46d36c337abb7729c))
* **customers:** add update_customer_optouts ([#168](https://github.com/customerio/customerio-ruby/issues/168)) ([44e3f08](https://github.com/customerio/customerio-ruby/commit/44e3f08c6c9803d426967601862a24fa0f30e2ab))
* **segments:** add and remove people in manual segments ([#170](https://github.com/customerio/customerio-ruby/issues/170)) ([a843b5f](https://github.com/customerio/customerio-ruby/commit/a843b5f9a93c94af074646ee8a78a3a6c3f01c9a))
* **segments:** add segment lookups to APIClient ([#169](https://github.com/customerio/customerio-ruby/issues/169)) ([6fd7b09](https://github.com/customerio/customerio-ruby/commit/6fd7b09fa23ff7d4f56461e42e92846220dfca6a))

## [6.4.0](https://github.com/customerio/customerio-ruby/compare/v6.3.0...v6.4.0) (2026-12-04)


### Features

* **broadcasts:** add broadcast action updates to APIClient ([#166](https://github.com/customerio/customerio-ruby/issues/166)) ([4acec5a](https://github.com/customerio/customerio-ruby/commit/4acec5aa5594db5ca88ae39344bc03d47a3cda0e))
* **broadcasts:** add broadcast lookups to APIClient ([#165](https://github.com/customerio/customerio-ruby/issues/165)) ([ce94243](https://github.com/customerio/customerio-ruby/commit/ce94243b45613005c817b46171acd117e8decee1))
* **transactional:** add transactional message lookups and optional send fields ([#164](https://github.com/customerio/customerio-ruby/issues/164)) ([76c76a3](https://github.com/customerio/customerio-ruby/commit/76c76a3f04a2ce082b807984ec9284c554dfa4f6))

## [6.3.0](https://github.com/customerio/customerio-ruby/compare/v6.2.0...v6.3.0) (2026-12-04)


### Features

* add create_import and get_import to APIClient ([#160](https://github.com/customerio/customerio-ruby/issues/160)) ([1f79d6e](https://github.com/customerio/customerio-ruby/commit/1f79d6eedb78be58c8197415e66f42e39c872138))
* one-key client for the new private key ([#155](https://github.com/customerio/customerio-ruby/issues/155)) ([57799de](https://github.com/customerio/customerio-ruby/commit/57799ded05f69ba0d12f39b17439ab109a8ec6c0))
* **transactional:** add transactional message lookups and optional send fields ([#164](https://github.com/customerio/customerio-ruby/issues/164)) ([76c76a3](https://github.com/customerio/customerio-ruby/commit/76c76a3f04a2ce082b807984ec9284c554dfa4f6))
