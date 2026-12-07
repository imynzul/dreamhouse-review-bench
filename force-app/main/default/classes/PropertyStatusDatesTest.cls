/**
 * Tests the "Property: Set Status Dates" flow and the
 * Price_Sold_Required_When_Closed validation rule.
 * Every save runs as a broker: a standard user who has only the dreamhouse
 * permission set.
 */
@isTest
private class PropertyStatusDatesTest {
    private static final String SOLD_PRICE_MESSAGE = 'Enter the sold price before you save a property with the status Closed.';

    private static User createBroker() {
        Profile standardUserProfile = [
            SELECT Name, Id
            FROM Profile
            WHERE
                UserType = 'Standard'
                AND PermissionsPrivacyDataAccess = FALSE
                AND PermissionsSubmitMacrosAllowed = TRUE
                AND PermissionsMassInlineEdit = TRUE
            LIMIT 1
        ];
        // GMT keeps "today" the same day for the test and for the flow
        User broker = new User(
            Alias = 'broker',
            Email = 'broker@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Broker',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = standardUserProfile.Id,
            TimeZoneSidKey = 'GMT',
            UserName = 'broker.statusdates@dreamhouse-testorg.com'
        );
        insert broker;
        PermissionSet ps = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'dreamhouse'
        ];
        insert new PermissionSetAssignment(
            AssigneeId = broker.Id,
            PermissionSetId = ps.Id
        );
        return broker;
    }

    private static Property__c readProperty(Id propertyId) {
        return [
            SELECT
                Status__c,
                Date_Pre_Market__c,
                Date_Listed__c,
                Date_Agreement__c,
                Date_Contracted__c,
                Date_Closed__c
            FROM Property__c
            WHERE Id = :propertyId
        ];
    }

    @isTest
    static void fillsDateWhenPropertyIsCreatedWithStatus() {
        System.runAs(createBroker()) {
            Property__c preMarket = new Property__c(
                Name = 'Pre Market',
                Status__c = 'Pre Market'
            );
            Property__c available = new Property__c(
                Name = 'Available',
                Status__c = 'Available'
            );
            Property__c underAgreement = new Property__c(
                Name = 'Under Agreement',
                Status__c = 'Under Agreement'
            );
            Property__c contracted = new Property__c(
                Name = 'Contracted',
                Status__c = 'Contracted'
            );
            Property__c closed = new Property__c(
                Name = 'Closed',
                Status__c = 'Closed',
                Price_Sold__c = 500000
            );
            Property__c noStatus = new Property__c(Name = 'No Status');

            Test.startTest();
            insert new List<Property__c>{
                preMarket,
                available,
                underAgreement,
                contracted,
                closed,
                noStatus
            };
            Test.stopTest();

            Date expected = Date.today();
            preMarket = readProperty(preMarket.Id);
            Assert.areEqual(expected, preMarket.Date_Pre_Market__c);
            Assert.isNull(preMarket.Date_Listed__c);
            Assert.isNull(preMarket.Date_Closed__c);
            Assert.areEqual(
                expected,
                readProperty(available.Id).Date_Listed__c
            );
            Assert.areEqual(
                expected,
                readProperty(underAgreement.Id).Date_Agreement__c
            );
            Assert.areEqual(
                expected,
                readProperty(contracted.Id).Date_Contracted__c
            );
            Assert.areEqual(expected, readProperty(closed.Id).Date_Closed__c);

            noStatus = readProperty(noStatus.Id);
            Assert.isNull(noStatus.Date_Pre_Market__c);
            Assert.isNull(noStatus.Date_Listed__c);
            Assert.isNull(noStatus.Date_Agreement__c);
            Assert.isNull(noStatus.Date_Contracted__c);
            Assert.isNull(noStatus.Date_Closed__c);
        }
    }

    @isTest
    static void fillsDateWhenStatusChanges() {
        System.runAs(createBroker()) {
            Property__c property = new Property__c(
                Name = 'Name',
                Status__c = 'Pre Market'
            );
            insert property;
            Date expected = Date.today();

            Test.startTest();
            property.Status__c = 'Available';
            update property;
            Assert.areEqual(
                expected,
                readProperty(property.Id).Date_Listed__c
            );

            property.Status__c = 'Under Agreement';
            update property;
            Assert.areEqual(
                expected,
                readProperty(property.Id).Date_Agreement__c
            );

            property.Status__c = 'Contracted';
            update property;
            Assert.areEqual(
                expected,
                readProperty(property.Id).Date_Contracted__c
            );

            property.Status__c = 'Closed';
            property.Price_Sold__c = 500000;
            update property;
            Test.stopTest();

            property = readProperty(property.Id);
            Assert.areEqual(expected, property.Date_Closed__c);
            Assert.areEqual(expected, property.Date_Pre_Market__c);
        }
    }

    @isTest
    static void keepsDateEnteredByBroker() {
        System.runAs(createBroker()) {
            Date lastWeek = Date.today().addDays(-7);
            Property__c created = new Property__c(
                Name = 'Created',
                Status__c = 'Available',
                Date_Listed__c = lastWeek
            );
            Property__c updated = new Property__c(
                Name = 'Updated',
                Status__c = 'Under Agreement'
            );
            insert new List<Property__c>{ created, updated };

            Test.startTest();
            updated.Status__c = 'Contracted';
            updated.Date_Contracted__c = lastWeek;
            update updated;
            Test.stopTest();

            Assert.areEqual(lastWeek, readProperty(created.Id).Date_Listed__c);
            Assert.areEqual(
                lastWeek,
                readProperty(updated.Id).Date_Contracted__c
            );
        }
    }

    @isTest
    static void doesNotFillDateAgainWhenStatusIsNotChanged() {
        System.runAs(createBroker()) {
            Property__c property = new Property__c(
                Name = 'Name',
                Status__c = 'Available'
            );
            insert property;

            Test.startTest();
            property.Date_Listed__c = null;
            property.Name = 'New Name';
            update property;
            Test.stopTest();

            Assert.isNull(readProperty(property.Id).Date_Listed__c);
        }
    }

    @isTest
    static void blocksClosedPropertyWithoutSoldPrice() {
        System.runAs(createBroker()) {
            Property__c property = new Property__c(
                Name = 'Name',
                Status__c = 'Contracted'
            );
            insert property;

            Test.startTest();
            Database.SaveResult updateResult = Database.update(
                new Property__c(Id = property.Id, Status__c = 'Closed'),
                false
            );
            Database.SaveResult insertResult = Database.insert(
                new Property__c(Name = 'Closed', Status__c = 'Closed'),
                false
            );
            Test.stopTest();

            Assert.isFalse(updateResult.isSuccess());
            Assert.areEqual(
                SOLD_PRICE_MESSAGE,
                updateResult.getErrors()[0].getMessage()
            );
            Assert.isFalse(insertResult.isSuccess());
            Assert.areEqual(
                SOLD_PRICE_MESSAGE,
                insertResult.getErrors()[0].getMessage()
            );

            property = readProperty(property.Id);
            Assert.areEqual('Contracted', property.Status__c);
            Assert.isNull(property.Date_Closed__c);
        }
    }
}
