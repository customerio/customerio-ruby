# Changelog

## [6.15.0](https://github.com/customerio/customerio-ruby/compare/v6.14.1...v6.15.0) (2026-12-16)


### Features

* **newsletters:** activate a repeatable send ([#239](https://github.com/customerio/customerio-ruby/issues/239)) ([37c5b57](https://github.com/customerio/customerio-ruby/commit/37c5b57903843ecc404e3e28987be79ffcdd2b53))

## [6.14.1](https://github.com/customerio/customerio-ruby/compare/v6.14.0...v6.14.1) (2026-12-11)


### Bug Fixes

* check required fields before sending ([#235](https://github.com/customerio/customerio-ruby/issues/235)) ([4110401](https://github.com/customerio/customerio-ruby/commit/4110401bd3fb2da19e0794dcd48fa243bf1bdfd8))

## [6.14.0](https://github.com/customerio/customerio-ruby/compare/v6.13.0...v6.14.0) (2026-12-10)


### Features

* **track:** unsubscribe a person from a delivery ([#233](https://github.com/customerio/customerio-ruby/issues/233)) ([40b6099](https://github.com/customerio/customerio-ruby/commit/40b6099dd0d0e0397e1ecf3fd30d557c83b61330))

## [6.13.0](https://github.com/customerio/customerio-ruby/compare/v6.12.0...v6.13.0) (2026-12-10)


### Features

* **customers:** list opted-out people ([#225](https://github.com/customerio/customerio-ruby/issues/225)) ([783455e](https://github.com/customerio/customerio-ruby/commit/783455eed1c63c00ce5d6b0e6c7a0981633013ee))
* **imports:** send geoset_id and geoset_mode on create_import ([#228](https://github.com/customerio/customerio-ruby/issues/228)) ([b82a4e4](https://github.com/customerio/customerio-ruby/commit/b82a4e4c702a0f5dca19fdaffc2fb66eb906c311))
* **newsletters:** trigger a repeatable send and cancel its triggers ([#230](https://github.com/customerio/customerio-ruby/issues/230)) ([0061e17](https://github.com/customerio/customerio-ruby/commit/0061e17d826fc7a7c368bbb5fbecedfa10642048))
* **track:** add account region, form submit and v2 entity calls ([#226](https://github.com/customerio/customerio-ruby/issues/226)) ([531cbd8](https://github.com/customerio/customerio-ruby/commit/531cbd8dc517a60e077e009c81fff2ba1ed839f2))
* **track:** send an event type from track and track_anonymous ([#229](https://github.com/customerio/customerio-ruby/issues/229)) ([f608396](https://github.com/customerio/customerio-ruby/commit/f60839615f23248c85cd9cec71203136d42360d4))

## [6.12.0](https://github.com/customerio/customerio-ruby/compare/v6.11.0...v6.12.0) (2026-12-08)


### Features

* **audit-logs:** add the audit log list and lookup calls ([#219](https://github.com/customerio/customerio-ruby/issues/219)) ([7eddb47](https://github.com/customerio/customerio-ruby/commit/7eddb47a10234fe5b49673d4843df200a461e950))
* **data-index:** add the attribute and event metadata calls ([#217](https://github.com/customerio/customerio-ruby/issues/217)) ([5e0b555](https://github.com/customerio/customerio-ruby/commit/5e0b555128beb1affbd4b7dccb2d82be8bf4b523))
* **live-notifications:** add the live notification start, update, end and status calls ([#220](https://github.com/customerio/customerio-ruby/issues/220)) ([73a279a](https://github.com/customerio/customerio-ruby/commit/73a279a0b085ef92e7c4ec8c459eab6150396541))
* **workspaces:** add the workspace list call ([#218](https://github.com/customerio/customerio-ruby/issues/218)) ([6a86828](https://github.com/customerio/customerio-ruby/commit/6a8682828e759d20c8743f49e78e122c27d19cf4))

## [6.11.0](https://github.com/customerio/customerio-ruby/compare/v6.10.0...v6.11.0) (2026-12-08)


### Features

* **esp:** add the email suppression calls ([#213](https://github.com/customerio/customerio-ruby/issues/213)) ([1879a0f](https://github.com/customerio/customerio-ruby/commit/1879a0f04f01050fd5fba4d3c7950d474f7a3907))
* **info:** add the IP address list call ([#212](https://github.com/customerio/customerio-ruby/issues/212)) ([e238279](https://github.com/customerio/customerio-ruby/commit/e238279fa8c21bd688221893edefad5edbc2206d))
* **subscription-center:** add subscription topic, channel and token calls ([#211](https://github.com/customerio/customerio-ruby/issues/211)) ([e6f0777](https://github.com/customerio/customerio-ruby/commit/e6f0777de4926f5fbb0fef5261a0b2e890347015))

## [6.10.0](https://github.com/customerio/customerio-ruby/compare/v6.9.0...v6.10.0) (2026-12-08)


### Features

* **assets:** add asset file and folder calls ([#205](https://github.com/customerio/customerio-ruby/issues/205)) ([fe154b4](https://github.com/customerio/customerio-ruby/commit/fe154b492ebf90eac0484d98e62b291f2333961b))
* **sender-identities:** add sender identity calls ([#207](https://github.com/customerio/customerio-ruby/issues/207)) ([4cb9831](https://github.com/customerio/customerio-ruby/commit/4cb9831724151cb5d3f0fc53a5149ce4297c20c9))


### Bug Fixes

* **api:** read asset upload IO as raw bytes, without binmode ([#210](https://github.com/customerio/customerio-ruby/issues/210)) ([189f9fa](https://github.com/customerio/customerio-ruby/commit/189f9fa3214493ca5596b3e3f5328f202178e3ef))
* **pipelines:** accept the identity shapes the API takes and check batch items ([#208](https://github.com/customerio/customerio-ruby/issues/208)) ([110a613](https://github.com/customerio/customerio-ruby/commit/110a613f7fbd50202f385dabc099e6244ebc0a94))

## [6.9.0](https://github.com/customerio/customerio-ruby/compare/v6.8.0...v6.9.0) (2026-12-07)


### Features

* **pipelines:** add pipelines client ([#204](https://github.com/customerio/customerio-ruby/issues/204)) ([ad93dea](https://github.com/customerio/customerio-ruby/commit/ad93deafa1d0465abd68d47b80d77b369f3367bc))

## [6.8.0](https://github.com/customerio/customerio-ruby/compare/v6.7.0...v6.8.0) (2026-12-07)


### Features

* **api:** accept unique on get_newsletter_content_metrics_links ([#201](https://github.com/customerio/customerio-ruby/issues/201)) ([7d72e0c](https://github.com/customerio/customerio-ruby/commit/7d72e0c3dfd9cb8a37a38504d8be0fc5e5f92f32))

## [6.7.0](https://github.com/customerio/customerio-ruby/compare/v6.6.0...v6.7.0) (2026-12-07)


### Features

* **api:** accept limit and sort on get_campaign_actions ([#191](https://github.com/customerio/customerio-ruby/issues/191)) ([cbc49fd](https://github.com/customerio/customerio-ruby/commit/cbc49fdd276dbc0f8d3965919f87f5028d7f3b71))
* **api:** add collection, content, sync and source read requests ([#195](https://github.com/customerio/customerio-ruby/issues/195)) ([f1422aa](https://github.com/customerio/customerio-ruby/commit/f1422aaf49b5f6e98848914297027878519765ea))
* **api:** add collection, content, sync, write and source write requests ([#196](https://github.com/customerio/customerio-ruby/issues/196)) ([0f5f0b7](https://github.com/customerio/customerio-ruby/commit/0f5f0b7795753c5fcdb0fc6173bc5ebd3f700ebc))
* **api:** add one-time send create, delete, send and schedule requests ([#194](https://github.com/customerio/customerio-ruby/issues/194)) ([adb0543](https://github.com/customerio/customerio-ruby/commit/adb0543fdca44d17554a291da6877529035ec471))
* **api:** add one-time send variant, translation and test group requests ([#193](https://github.com/customerio/customerio-ruby/issues/193)) ([9f3efbe](https://github.com/customerio/customerio-ruby/commit/9f3efbebd1c7edd09641aa6231baa2845a475e27))
* **broadcasts:** accept phone numbers on trigger_broadcast ([#192](https://github.com/customerio/customerio-ruby/issues/192)) ([f172e65](https://github.com/customerio/customerio-ruby/commit/f172e65b5768a16fe167a247a25e26b846cf783a))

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
