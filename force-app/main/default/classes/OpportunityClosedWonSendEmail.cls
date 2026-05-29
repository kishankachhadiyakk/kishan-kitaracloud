public with sharing class OpportunityClosedWonSendEmail {
	@AuraEnabled(cacheable=true)
    public static FieldSetResponse getFieldSetData(String recordId, String fieldSetName) {
        FieldSetResponse response = new FieldSetResponse();
        
        try {
            // Get Field Set members
            Schema.FieldSet fieldSet = Schema.SObjectType.Opportunity.fieldSets.getMap().get(fieldSetName);
            
            if (fieldSet == null) {
                throw new AuraHandledException('Field Set not found: ' + fieldSetName);
            }
            
            // Build list of field API names
            List<String> fieldApiNames = new List<String>();
            List<FieldDetail> fieldDetails = new List<FieldDetail>();
            
            for (Schema.FieldSetMember member : fieldSet.getFields()) {
                fieldApiNames.add(member.getFieldPath());
                
                FieldDetail detail = new FieldDetail();
                detail.label = member.getLabel();
                detail.apiName = member.getFieldPath();
                detail.type = String.valueOf(member.getType());
                detail.required = member.getRequired() || member.getDbRequired();
                
                // Get additional field metadata
                Schema.DescribeFieldResult fieldDescribe = member.getSObjectField().getDescribe();
                
                // Handle reference fields
                if (fieldDescribe.getType() == Schema.DisplayType.REFERENCE) {
                    List<Schema.SObjectType> referenceToList = fieldDescribe.getReferenceTo();
                    if (!referenceToList.isEmpty()) {
                        detail.referenceObjectName = String.valueOf(referenceToList[0]);
                        detail.refObjectLabel = referenceToList[0].getDescribe().getLabel();
                    }
                } 
                
                fieldDetails.add(detail);
            }
            
            response.fieldDetails = fieldDetails;
            
            // Get current field values for the record
            if (String.isNotBlank(recordId) && !fieldApiNames.isEmpty()) {
                String query = 'SELECT Id, ' + String.join(fieldApiNames, ', ') + 
                              ' FROM Opportunity WHERE Id = :recordId LIMIT 1';
                
                Opportunity opp = Database.query(query);
                
                // Populate values in fieldDetails
                for (FieldDetail detail : fieldDetails) {
                    detail.value = opp.get(detail.apiName);               
                }
            }
            
        } catch (Exception e) {
            throw new AuraHandledException('Error fetching field set data: ' + e.getMessage());
        }
        
        return response;
    }
    
    // Wrapper classes
    public class FieldSetResponse {
        @AuraEnabled public List<FieldDetail> fieldDetails { get; set; }
    }
    
    public class FieldDetail {
        @AuraEnabled public String label { get; set; }
        @AuraEnabled public String apiName { get; set; }
        @AuraEnabled public String type { get; set; }
        @AuraEnabled public String referenceObjectName { get; set; }
        @AuraEnabled public String refObjectLabel { get; set; }
        @AuraEnabled public Boolean required { get; set; }
        @AuraEnabled public Object value { get; set; }
        @AuraEnabled public String accountName { get; set; }
        @AuraEnabled public Boolean isAccountField { get; set; }
    }
}