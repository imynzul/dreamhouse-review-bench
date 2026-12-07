public with sharing class PropertyTriggerHandler {
    private static final String STATUS_CONTRACTED = 'Contracted';
    private static final String STATUS_CLOSED = 'Closed';
    private static final String DATE_FORMAT = 'yyyy-MM-dd';

    /**
     * Fills the status date of the given properties
     * @param properties Properties that are being inserted or updated
     */
    public static void setStatusDates(List<Property__c> properties) {
        for (Property__c property : properties) {
            if (property.Status__c == STATUS_CONTRACTED) {
                property.Date_Contracted__c = getOwnerToday(property);
            } else if (property.Status__c == STATUS_CLOSED) {
                property.Date_Closed__c = getOwnerToday(property);
            }
        }
    }

    /**
     * Gets today's date in the time zone of the property owner
     * @param property Property that is being saved
     * @return Today's date for the owner of the property
     */
    private static Date getOwnerToday(Property__c property) {
        List<User> owners = [
            SELECT TimeZoneSidKey
            FROM User
            WHERE Id = :property.OwnerId
        ];

        if (owners.isEmpty()) {
            return System.today();
        }

        return Date.valueOf(
            System.now().format(DATE_FORMAT, owners[0].TimeZoneSidKey)
        );
    }
}
