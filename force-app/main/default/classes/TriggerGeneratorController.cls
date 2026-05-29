/**@@
#APEX CLASS NAME  : TriggerGeneratorController
#DESCRIPTION      : This Apex class used to Create Trigger Fo All Sobject
@@**/
public with sharing class TriggerGeneratorController {
    
    /**@@
		#Method Name   : getSObjectNames
        #DESCRIPTION   : This method is used to Get All SObject
		#Return Type   : List<String>
    @@**/
    @AuraEnabled(cacheable=true)
    public static List<String> getSObjectNames() {
        List<String> objectNames = new List<String>();
        
        for (Schema.SObjectType t : Schema.getGlobalDescribe().values()) {
            Schema.DescribeSObjectResult d = t.getDescribe();
            if (d.isCreateable() && d.isUpdateable() &&
                !d.getName().endsWith('__Share') &&
                !d.getName().endsWith('__Tag') &&
                !d.getName().contains('ChangeEvent')) {
                    objectNames.add(d.getName());
                }
        }
        
        objectNames.sort(); // Now sort the variable, not the class
        return objectNames;
    }// END OF METHOD
    
    /**@@
		#Method Name   : createTrigger
        #DESCRIPTION   : This method is used to Create trigger Using Tooling API
		#Paramaters    : objectName
		#Return Type   : String
    @@**/
    @AuraEnabled
    public static String createTrigger(String objectName) {
        try{
        String triggerName = objectName + 'HistoryTrigger';
        system.debug('triggerName=='+triggerName);
        
        // Step 1: Get the EntityDefinition ID for the object
        String objectId = '';
        List<EntityDefinition> entityDefs = [SELECT Id FROM EntityDefinition WHERE QualifiedApiName = :objectName LIMIT 1];
        if (entityDefs.isEmpty()) {
            throw new AuraHandledException('Invalid object name: ' + objectName);
        }
        objectId = entityDefs[0].Id;
        
        // Step 2: Check if trigger already exists
        HttpRequest ch = new HttpRequest();
        ch.setEndpoint('callout:ToolingAPI_NC/services/data/v60.0/tooling/query/?q=' +
                       EncodingUtil.urlEncode('SELECT Id FROM ApexTrigger WHERE Name = \'' + triggerName + '\'', 'UTF-8'));
        ch.setMethod('GET');
        HttpResponse cr = new Http().send(ch);
        
        if (cr.getStatusCode() >= 200 && cr.getStatusCode() < 300) {
            Map<String, Object> qr = (Map<String, Object>) JSON.deserializeUntyped(cr.getBody());
            if (((List<Object>) qr.get('records')).size() > 0) {
                return 'Trigger already exists: ' + triggerName;
            }
        } else {
            throw new AuraHandledException('Failed to query existing triggers. Status: ' + cr.getStatus() + ' Body: ' + cr.getBody());
        }
        
        // Trigger body
        String triggerBody = 'trigger ' + triggerName + ' on ' + objectName + ' (before update, after update) {\n' +
            '    UniversalTriggerHandler.handle(\n' +
            '        Trigger.isBefore, Trigger.isAfter, Trigger.isInsert, Trigger.isUpdate,\n' +
            '        Trigger.isDelete, Trigger.isUndelete, Trigger.new, Trigger.old,\n' +
            '        Trigger.newMap, Trigger.oldMap);\n' +
            '}';
        
        system.debug('triggerBody=='+triggerBody);
        // Tooling API payload
        
        
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:ToolingAPI_NC/services/data/v61.0/tooling/sobjects/ApexTrigger');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        Map<String, Object> payload = new Map<String, Object>{
            'Name' => triggerName,
                'TableEnumOrId' => objectName,
                'Body' => triggerBody,
                'ApiVersion' => 61.0
                };
                    req.setBody(JSON.serialize(payload));
        
        Http http = new Http();
        HttpResponse res = http.send(req);
        system.debug('res=='+res);
        system.debug('res.getBody()=='+res.getBody());
        
        if (res.getStatusCode() == 201 || res.getStatusCode() == 200) {
            return '✅ Trigger created: ' + triggerName;
        }else {
            throw new AuraHandledException('Tooling API error: Status: ' + res.getStatus() + ' Body: ' + res.getBody());
        }
        }catch (Exception ex){NileException.logException(ex);return null; 
       }
    }// END OF METHOD
    
    
}// END OF CLASS