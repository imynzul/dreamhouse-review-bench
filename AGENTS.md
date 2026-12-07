# Project rulebook

Standards, architecture decisions and client goals of this project. A reviewer checks every change against these rules.

- A rule is here only if a static tool cannot check it and a good Salesforce developer who is new to the project could get it wrong.
- Each rule has an example of right, wrong, and a case where the rule does not apply.
- "If broken" says whether a break fails the review or is a comment only.
- Rulebook version: 1 (2026-12-07). 15 rules.

```
R-001  Simple record automation is declarative, Apex comes last
Rule:            Automation that only reads or sets fields on the record being saved is built with the
                 simplest declarative tool that does the job: a formula field or validation rule first,
                 then a before-save record-triggered Flow. Apex is used only when a Flow cannot do it,
                 and the change description must say why.
Why:             The client's admins maintain the org after the project. They can read and change a Flow.
                 They cannot change Apex.

Right:           Story: "When the status becomes Closed, fill Date Closed." Built as a before-save
                 record-triggered Flow on Property__c that runs when Status__c changes.
Wrong:           The same story built as an Apex trigger with a handler class and a test class. The tests
                 pass and the date is filled. Nothing is technically broken, but the admins cannot
                 maintain it.
Does not apply:  Story: "When the address of an existing property changes, look up the coordinates again."
                 This needs a callout. A before-save Flow cannot make one, so Apex is justified here
                 (see R-002 for its shape). Also: a rule like "Price Sold is required when the status is
                 Closed" is a validation rule; do not ask for a Flow there.

If broken:       the review fails
Source:          invented client decision
```

```
R-002  When automation needs Apex, a Flow still starts it
Rule:            If automation needs Apex (a callout, logic a Flow cannot express), the Apex is an
                 invocable action that takes a list and returns a list, and a Flow calls it.
                 No Apex trigger is added.
Why:             One place shows what happens when a record changes: the Flows. Admins can see the step,
                 switch it off, or change when it runs, without a developer.

Right:           Story: "Geocode the address when a property is created." The existing screen flow calls
                 the invocable action GeocodingService.geocodeAddresses. A later story reuses the same
                 action from a record-triggered Flow with an asynchronous path.
Wrong:           A new PropertyTrigger that calls the geocoder from a @future method. The tests pass with
                 a callout mock. But now part of the automation is hidden in code, and the Flow and the
                 trigger can both write the coordinates.
Does not apply:  Apex that a component calls directly, such as PropertyController.getPagedPropertyList.
                 That is not automation. It stays @AuraEnabled and does not need to be invocable.

If broken:       the review fails
Source:          existing code: flows/Create_property.flow-meta.xml (lines 3-48), classes/GeocodingService.cls (line 4)
```

```
R-003  Automation fills empty fields; it never overwrites what a broker entered
Rule:            Automation may set a business field only when the field is empty. It must not replace a
                 value that a broker typed, and it must not run again on every later save.
Why:             Brokers back-date events (a contract signed last Friday is entered on Monday). If the
                 system overwrites the date with today, reports on time-to-close are wrong and the
                 brokers stop trusting the data.

Right:           Story: "Fill Date Closed when the status becomes Closed." The Flow runs only when
                 Status__c changes to Closed and sets Date_Closed__c only if it is empty.
Wrong:           The Flow runs on every save while the status is Closed and always sets Date_Closed__c to
                 today. The test creates a property, sets the status, and finds today's date, so it
                 passes. A broker who typed last Friday loses that value, and any later edit of the
                 record moves the date again.
Does not apply:  Fields the system owns. The coordinates in Location__c must be replaced when the address
                 changes; keeping the old ones would be the bug. Formula fields such as
                 Days_On_Market__c are also outside this rule.

If broken:       the review fails
Source:          invented client decision
```

```
R-004  One record is read and saved with Lightning Data Service, not Apex
Rule:            To show or save fields of a single record, use Lightning Data Service: getRecord,
                 lightning-record-form, updateRecord. Write Apex only for what it cannot do: a filtered
                 list of many records, files, a callout.
Why:             Lightning Data Service respects field permissions, shares its cache between panels and
                 needs no test class. Each extra Apex method is code to secure, test and keep.

Right:           Story: "Show the broker's phone on the property page." brokerCard reads the Broker__c
                 lookup with getRecord and shows the broker with lightning-record-form.
Wrong:           A new PropertyController.getBrokerForProperty(Id) method and a wire to it. It works and
                 its test passes, but it duplicates the platform and does not refresh when the record is
                 edited elsewhere on the page.
Does not apply:  The paged, filtered property list (getPagedPropertyList) and the pictures of a property
                 (getPictures) need Apex. So does the picture upload in propertyCarousel: it compresses
                 the image first, which the standard upload component cannot do (the comment at
                 propertyCarousel.js lines 59-60 says so).

If broken:       comment only
Source:          existing code: lwc/brokerCard/brokerCard.js, lwc/propertySummary/propertySummary.js, lwc/daysOnMarket/daysOnMarket.js, lwc/propertyMap/propertyMap.js
```

```
R-005  The "dreamhouse" permission set is the only way access is given, and it must be complete
Rule:            Every change that adds a field, a tab, or an Apex class called from a component or a
                 Flow also adds it to the dreamhouse permission set, in the same change. No profile and
                 no second permission set is added.
Why:             Brokers get exactly this one permission set. Whatever is missing from it works for the
                 developer (an administrator) and fails for every broker on the first day.

Right:           Story: "Add an Open House Date to properties." The change contains the field and a
                 fieldPermissions entry for it in dreamhouse.permissionset-meta.xml.
Wrong:           The field is added, shown in a component, and the permission set is not touched. Apex
                 tests run with full access and Jest tests mock the data, so everything is green.
                 Brokers see an empty value.
Does not apply:  A field that is required on the object, or a master-detail field: these cannot be listed
                 in a permission set and the deploy fails if they are. An Apex class that is only called
                 by other Apex, and test classes, need no entry. A formula field gets read access only.

If broken:       the review fails
Source:          existing code: permissionsets/dreamhouse.permissionset-meta.xml, .forceignore (line 11)
```

```
R-006  Apex that brokers reach is tested as a broker
Rule:            A test for Apex called from a component or a Flow runs the call inside System.runAs with
                 a standard user who has only the dreamhouse permission set. Test data may be created as
                 the administrator before that.
Why:             It is the only automatic proof that the permission set is enough (R-005) and that
                 WITH USER_MODE does not hide the data from real users.

Right:           Story: "Add a status filter to the property list." The new test follows
                 TestPropertyController.testGetPagedPropertyList: create the user, assign the permission
                 set, create data as admin, call the method as the user, check the result.
Wrong:           The new test calls the method directly as the test-running user. It passes, coverage is
                 fine, and a missing field permission is not found until a broker reports it.
Does not apply:  Apex with no user-facing entry point (a helper called only by other Apex), and the
                 demo-only SampleDataController. Do not ask for runAs there.

If broken:       comment only
Source:          existing code: classes/TestPropertyController.cls (lines 22-71)
```

```
R-007  Panels talk through the two message channels; a parent and its child talk directly
Rule:            Components that an admin places separately on a page talk only through Lightning Message
                 Service, on the existing channels FiltersChange and PropertySelected. A component and a
                 child inside its own template use properties (down) and CustomEvent (up).
Why:             The client's admins rearrange pages in App Builder. A panel must keep working when it is
                 moved, removed or put on another page. Hidden links between panels break that.

Right:           Story: "Show a mortgage estimate for the selected property." A new exposed component
                 subscribes to PropertySelected, like propertyMap does.
Wrong:           propertyTileList gets the new panel embedded in its template and passes it the Id, or
                 the new panel listens to a window event, or a third channel is added that carries the
                 same property Id. Jest tests each component alone, so they pass. On the Property Finder
                 page, where the map and not the tile list publishes the selection, the panel stays empty.
Does not apply:  propertyTile inside propertyTileList, and paginator inside propertyTileList. They are
                 parent and child. Asking for a message channel there would be wrong.

If broken:       the review fails
Source:          existing code: messageChannels/*.xml, lwc/propertyFilter/propertyFilter.js (line 58), lwc/propertyTileList/propertyTileList.js (lines 37, 68), lwc/propertyTile/propertyTile.js (lines 22-25)
```

```
R-008  A panel about "the selected property" works on an app page and on a record page
Rule:            A component that shows details of one property and can be placed on an app page takes
                 the property from both sources: the recordId given by a record page, and the
                 PropertySelected message. It shows a friendly "select a property" state when it has none.
Why:             The same panel is reused on the search pages and on the property record page. Admins
                 expect to drop it on either.

Right:           Story: "Mortgage estimate panel." Built like propertySummary: an @api recordId setter
                 that stores the Id, a subscription that stores the Id from the message, one getRecord
                 wire on the stored Id.
Wrong:           The panel only subscribes to the message. Its Jest test publishes a message and passes.
                 On the property record page it never shows anything, because nobody publishes there.
Does not apply:  A component whose metadata offers it only for record pages, such as propertyCarousel,
                 brokerCard and propertyLocation. recordId alone is correct for them.

If broken:       comment only
Source:          existing code: lwc/propertySummary/propertySummary.js (lines 31-38, 52-69), lwc/propertyMap/propertyMap.js, lwc/daysOnMarket/daysOnMarket.js
```

```
R-009  Lists of properties are paged on the server
Rule:            Any list of properties shown to a user is filtered, sorted and paged in the query and
                 returned as a PagedResult with the total count. No "load everything and filter or slice
                 in JavaScript".
Why:             The sample data is small. The brokerage has thousands. Loading all of them is
                 slow on a phone and stops working at the platform limits.

Right:           Story: "Add a 'my listings' view." It reuses getPagedPropertyList with one more filter
                 and the existing paginator.
Wrong:           A new method returns List<Property__c> with LIMIT 2000 and the component filters the
                 array in JavaScript. The Apex test inserts 5 records and passes. With real data the
                 page is slow and silently drops everything after record 2000.
Does not apply:  A short list that belongs to one record, such as the pictures of one property
                 (getPictures). A plain list is fine there.

If broken:       the review fails
Source:          existing code: classes/PropertyController.cls (lines 15-76), classes/PagedResult.cls, lwc/paginator/paginator.js
```

```
R-010  A property filter is added in every place of the filter chain
Rule:            A new search filter is added together in: the propertyFilter component (including its
                 Reset), a field on the FiltersChange channel, both consumers (propertyTileList and
                 propertyListMap), and both queries in getPagedPropertyList (the count and the records),
                 with a safe default when the value is null.
Why:             Two pages use the same filter panel. The count and the records come from two separate
                 queries. If one place is forgotten, the pages disagree or the page counter lies.

Right:           Story: "Filter by status." Status is added to the filter panel and its Reset, to the
                 channel, to both list components, and to the WHERE of both queries.
Wrong:           Status is added to the records query and to propertyTileList only. The Apex test checks
                 only result.records.size() and passes; each Jest test covers one component and passes.
                 The paginator shows "23 items" above 4 tiles, and the map on Property Finder ignores
                 the filter.
Does not apply:  A change that is not a user filter: a badge on the tile, a new sort order, a new column
                 in the result. These touch the query or the tile but not the channel or the filter panel.

If broken:       the review fails
Source:          existing code: lwc/propertyFilter/propertyFilter.js, messageChannels/FiltersChange.messageChannel-meta.xml, lwc/propertyTileList/propertyTileList.js (lines 51-56), lwc/propertyListMap/propertyListMap.js (lines 169-174), classes/PropertyController.cls (lines 37-74)
```

```
R-011  The user always sees a failure
Rule:            When loading data fails, the component shows c-error-panel with the error. When a user
                 action fails (save, upload, import), the user gets a toast with the message taken with
                 reduceErrors. An error is never only logged to the console or caught and dropped.
Why:             Brokers work on phones at viewings. They have no console. A silent failure means a
                 picture or a price they believe is saved is not.

Right:           Story: "Let brokers change the price from the summary panel." On a failed save the panel
                 shows a toast with the reason (for example a validation rule message).
Wrong:           catch (error) { console.error(error); }. The Jest tests cover the successful save and
                 pass. In production the save fails on a validation rule and the broker sees nothing.
Does not apply:  A state that is not a failure: "no property selected yet" or "no pictures yet". These
                 show a friendly empty state, not an error (daysOnMarket.html lines 31-35,
                 propertyCarousel.html lines 20-29).

If broken:       the review fails
Source:          existing code: lwc/errorPanel/errorPanel.js, lwc/ldsUtils/ldsUtils.js, lwc/propertyTileList/propertyTileList.html (lines 25-30), lwc/barcodeScanner/barcodeScanner.js (lines 50-76)
```

```
R-012  After a write through Apex, refresh what is on screen
Rule:            A component that changes data through an Apex method then refreshes the data the page
                 shows: refreshApex for wired Apex results, notifyRecordUpdateAvailable for records read
                 with getRecord. Not a page reload, and not removing cacheable=true from the read method.
Why:             Several panels show the same property. Without a refresh, the user saves and still sees
                 the old value in the next panel, and saves again.

Right:           Story: "Upload a picture." propertyCarousel calls createFile and then
                 refreshApex(this.pictures), so the new picture appears.
Wrong:           A new "mark as sold" button calls Apex that updates the property. The summary panel
                 still shows the old status. The developer "fixes" it with window.location.reload(), or
                 by making the read method non-cacheable. Jest mocks the Apex call, so tests pass.
Does not apply:  A save through lightning-record-form or updateRecord. Lightning Data Service updates the
                 getRecord wires by itself. Do not ask for notifyRecordUpdateAvailable there.

If broken:       comment only
Source:          existing code: lwc/propertyCarousel/propertyCarousel.js (lines 84-91)
```

```
R-013  Sold price and assessed value stay out of lists, tiles, maps and messages
Rule:            Price_Sold__c and Assessed_Value__c are confidential. They are not selected by list
                 queries, not shown on tiles, map tooltips or summary panels, and not put in a message
                 channel payload. They are visible only on the property record page, under field
                 permissions.
Why:             The brokerage shows the search pages to clients on a shared screen during meetings.
                 What another seller got, or what the assessor thinks, must not appear there.

Right:           Story: "Show a 'Sold' badge on closed properties." The tile shows the badge from
                 Status__c. The list query is not given the sold price.
Wrong:           The developer adds Price_Sold__c to the SELECT of getPagedPropertyList "to have it
                 handy" and shows "Sold for $…" on the tile. All tests pass; the feature even looks
                 better in the demo.
Does not apply:  The asking price, Price__c. It is public and already on the tile. And a getRecord or
                 lightning-record-form on the property record page that includes Price_Sold__c: that
                 page is the allowed place.

If broken:       the review fails
Source:          invented client decision
```

```
R-014  Business values the admins will tune live in custom metadata, not in code
Rule:            A number or list that the business may change (day thresholds, price limits, an interest
                 rate, the statuses counted as "active") is stored in a custom metadata type and read
                 from there. It is not hard-coded in JavaScript, Apex, or a Flow, and never in two places.
Why:             The brokerage reviews these values every quarter. A change must be a setup change by an
                 admin, not a release.

Right:           Story: "Warn when a property is on the market too long." The warning and alert day
                 limits come from a custom metadata record that both the component and any Flow read.
Wrong:           const MAX_DAYS_WARNING_STATUS = 60 in the component and "60 days" typed again in the
                 template, and 60 a third time in a Flow decision. Tests pass, because they use the
                 same constants.
Does not apply:  Technical and layout constants: the 350 ms typing delay in propertyFilter, the map zoom
                 level, the page size of 9 that fits the 3 x 3 tile grid, the 2000-row OFFSET limit of
                 the platform in paginator.

If broken:       comment only
Source:          invented client decision
```

```
R-015  No property, broker or contact data goes to a new external service
Rule:            The only external service that may receive record data is the geocoding service already
                 in use, and it receives the address only. A change that adds any other outbound call, a
                 remote site, a named credential or a CSP trusted site must name the brokerage's approval
                 in its description.
Why:             Addresses, prices and contact details of sellers are personal and commercially
                 sensitive. The brokerage approved one vendor and has to answer to its clients for any
                 other.

Right:           Story: "Mortgage estimate panel." The interest rate is a value the admins maintain
                 (R-014). The monthly payment is calculated in the component. Nothing leaves the org.
Wrong:           The panel calls a public mortgage-rate API from the browser with the price and the zip
                 code, and the change adds a CSP trusted site for it. Jest mocks fetch, so tests pass.
Does not apply:  Loading map tiles and sample pictures from the two sites already trusted
                 (cspTrustedSites/*.xml): no record field is sent. And reusing the existing
                 GeocodingService for a new story.

If broken:       the review fails
Source:          invented client decision
```
