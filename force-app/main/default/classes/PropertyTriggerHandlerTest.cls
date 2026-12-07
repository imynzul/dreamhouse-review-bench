@isTest
private class PropertyTriggerHandlerTest {
    private static final Decimal MOCK_PRICE_SOLD = 450000;

    private static Property__c getProperty(Id propertyId) {
        return [
            SELECT Status__c, Date_Contracted__c, Date_Closed__c
            FROM Property__c
            WHERE Id = :propertyId
        ];
    }

    @isTest
    static void testInsertContracted() {
        Property__c property = new Property__c(
            Name = 'Name',
            Status__c = 'Contracted'
        );

        Test.startTest();
        insert property;
        Test.stopTest();

        property = getProperty(property.Id);
        Assert.areEqual(System.today(), property.Date_Contracted__c);
        Assert.isNull(property.Date_Closed__c);
    }

    @isTest
    static void testInsertClosed() {
        Property__c property = new Property__c(
            Name = 'Name',
            Status__c = 'Closed',
            Price_Sold__c = MOCK_PRICE_SOLD
        );

        Test.startTest();
        insert property;
        Test.stopTest();

        property = getProperty(property.Id);
        Assert.areEqual(System.today(), property.Date_Closed__c);
        Assert.isNull(property.Date_Contracted__c);
    }

    @isTest
    static void testInsertWithoutStatus() {
        Property__c property = new Property__c(Name = 'Name');

        Test.startTest();
        insert property;
        Test.stopTest();

        property = getProperty(property.Id);
        Assert.isNull(property.Date_Contracted__c);
        Assert.isNull(property.Date_Closed__c);
    }

    @isTest
    static void testUpdateToContracted() {
        Property__c property = new Property__c(Name = 'Name');
        insert property;

        Test.startTest();
        property.Status__c = 'Contracted';
        update property;
        Test.stopTest();

        property = getProperty(property.Id);
        Assert.areEqual(System.today(), property.Date_Contracted__c);
        Assert.isNull(property.Date_Closed__c);
    }

    @isTest
    static void testUpdateToClosed() {
        Property__c property = new Property__c(
            Name = 'Name',
            Status__c = 'Contracted'
        );
        insert property;

        Test.startTest();
        property.Status__c = 'Closed';
        property.Price_Sold__c = MOCK_PRICE_SOLD;
        update property;
        Test.stopTest();

        property = getProperty(property.Id);
        Assert.areEqual(System.today(), property.Date_Contracted__c);
        Assert.areEqual(System.today(), property.Date_Closed__c);
    }

    @isTest
    static void testClosedWithoutPriceSold() {
        Property__c property = new Property__c(
            Name = 'Name',
            Status__c = 'Contracted'
        );
        insert property;

        Test.startTest();
        property.Status__c = 'Closed';
        Database.SaveResult result = Database.update(property, false);
        Test.stopTest();

        Assert.isFalse(result.isSuccess());
        Assert.areEqual(
            StatusCode.FIELD_CUSTOM_VALIDATION_EXCEPTION,
            result.getErrors()[0].getStatusCode()
        );
        property = getProperty(property.Id);
        Assert.areEqual('Contracted', property.Status__c);
        Assert.isNull(property.Date_Closed__c);
    }
}
