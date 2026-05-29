public without sharing class FileAccessHelper {
    public static Map<Id, ContentVersion> getAccessibleChangeLogs(Set<Id> recordIds, Integer monthWindow, Date today, String objectApiName) {
        Map<Id, ContentVersion> result = new Map<Id, ContentVersion>();
        System.debug('recordIds@@' + recordIds);
        
        List<ContentVersion> versions = [
            SELECT Id, ContentDocumentId, Title, VersionData, CreatedDate, sObject_RecordId__c 
            FROM ContentVersion 
            WHERE sObject_RecordId__c IN :recordIds
            AND IsLatest = true
        ];
        System.debug('FetchedContentVersions@@' + versions);

        for (ContentVersion cv : versions) {
            Date created = cv.CreatedDate.date();
            Date expiry = created.addMonths(monthWindow);
            if (today <= expiry) {
                result.put(cv.sObject_RecordId__c, cv);
            }
        }

        System.debug('result@@' + result);
        return result;
    }
}