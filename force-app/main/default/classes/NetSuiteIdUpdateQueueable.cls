public class NetSuiteIdUpdateQueueable implements Queueable {
    
    private Map<Id, String> mapIdWithNetSuiteId;
    
    /**
     * @description :	Constructor for the queueable job
     * @param 		: 	mapIdWithNetSuiteId Map of Salesforce record Ids to NetSuite Ids
     */
    public NetSuiteIdUpdateQueueable(Map<Id, String> mapIdWithNetSuiteId) {
        try {
            this.mapIdWithNetSuiteId = mapIdWithNetSuiteId != null ? mapIdWithNetSuiteId : new Map<Id, String>();
        } catch (Exception e) {
            NileException.logException(e);
        }
    }
    
    /**
     * @description Execute method for the queueable job
     * @param context QueueableContext
     */
    public void execute(QueueableContext context) {
        try {
            if (mapIdWithNetSuiteId == null || mapIdWithNetSuiteId.isEmpty()) {
                return;
            }
            
            // Create a list to hold all records to update
            List<SObject> recordsToUpdate = new List<SObject>();
            
            for (Id recordId : mapIdWithNetSuiteId.keySet()) {
                String netSuiteId = mapIdWithNetSuiteId.get(recordId);
                SObjectType objectType = recordId.getSObjectType();
                String sObjectTypeName = objectType.getDescribe().getName();
                SObject record;
                
                // Create the appropriate SObject instance based on Id type
                switch on sObjectTypeName {
                    when 'User' {
                        record = new User(Id = recordId, NetSuite_Id__c = netSuiteId);
                    }
                    when 'Product2' {
                        record = new Product2(Id = recordId, NetSuite_Id__c = netSuiteId);
                    }
                    when 'Partner__c' {
                        record = new Partner__c(Id = recordId, NetSuite_Id__c = netSuiteId);
                    }
                    when 'Account' {
                        record = new Account(Id = recordId, NetSuite_Id__c = netSuiteId);
                    }
                    when 'Order' {
                        record = new Order(Id = recordId, NetSuite_Id__c = netSuiteId);
                    }
                    when else {
                        System.debug(LoggingLevel.WARN, 'Unsupported SObject type: ' + sObjectTypeName);
                        continue; // Skip unsupported types
                    }
                }
                
                recordsToUpdate.add(record);
            }
            
            if (!recordsToUpdate.isEmpty()) {
                update recordsToUpdate;
            }
            
        } catch (Exception e) {
            NileException.logException(e);
        }
    }
}