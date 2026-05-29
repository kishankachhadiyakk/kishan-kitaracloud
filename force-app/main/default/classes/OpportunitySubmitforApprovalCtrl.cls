public without sharing class OpportunitySubmitforApprovalCtrl {
	/**@@
        #Method Name   : getFieldSetFields
        #DESCRIPTION   : This method is used to get Opportunity Fields using FieldSet
        #Paramaters    : fieldSetName (String), OpportunityId (Id)
        #Return Type   : List<FieldDetail>
    @@**/
    @AuraEnabled
    public static List<FieldDetail> getFieldSetFields(String fieldSetName, Id recordId) {
        try{
            String sobjType;
            if (recordId != null) {
                Schema.SObjectType objType = recordId.getSObjectType();
                System.debug('SObject Type: ' + objType);
                sobjType = objType.getDescribe().getName();
            }
            Schema.FieldSet fieldSet = Schema.SObjectType.Opportunity.fieldSets.getMap().get(fieldSetName);
            List<FieldDetail> fieldDetails = new List<FieldDetail>();
            if (fieldSet != null) {
                // Build a map of field types
                Map<String, Schema.SObjectField> fieldsMap = Schema.SObjectType.Opportunity.fields.getMap();
                // Query the record dynamically
                List<String> fieldApiNames = new List<String>();
                for (Schema.FieldSetMember fsm : fieldSet.getFields()) {
                    fieldApiNames.add(fsm.getFieldPath());
                }
                
                String fieldApiNamesString = String.join(fieldApiNames, ', ');
                String query = 'SELECT ' + fieldApiNamesString + ' FROM Opportunity WHERE Id = :recordId';
                Opportunity oppRecord = Database.query(query);
                
                // Populate FieldDetail list with type, value, and metadata
                for (Schema.FieldSetMember fsm : fieldSet.getFields()) {
                    system.debug(fsm+'===========================');
                    Schema.SObjectField fieldSchema = fieldsMap.get(fsm.getFieldPath());
                    Schema.DescribeFieldResult fieldDescribe = fieldSchema.getDescribe();
                    
                    String type = fieldDescribe.getType().name();
                    String label = fsm.getLabel() == 'Name' ? 'Opportunity Name' : fsm.getLabel();
                    String value = String.valueOf(oppRecord.get(fsm.getFieldPath()));
                    // Get reference object API name if it's a reference field
                    String referenceObjectName = null;
                    
                    FieldDetail fieldDetail = new FieldDetail();
                    
                    if (type == 'REFERENCE') {
                        List<Schema.sObjectType> referenceTo = fieldDescribe.getReferenceTo();
                        if (!referenceTo.isEmpty()) {
                            system.debug(referenceTo+'===referenceTo');
                            system.debug(referenceTo[0].getDescribe().getLabel()+'=====referenceTo[0].getDescribe().getName()');
                            referenceObjectName = referenceTo[0].getDescribe().getName();
                            fieldDetail.refObjectLabel = referenceTo[0].getDescribe().getLabel();
                        }
                    }
                    
                    fieldDetail.label = label;
                    fieldDetail.value = value;
                    fieldDetail.apiName = fsm.getFieldPath();
                    fieldDetail.type = type;
                    fieldDetail.referenceObjectName = referenceObjectName;
					fieldDetail.required = fsm.getRequired();                    
                    fieldDetails.add(fieldDetail);
                }
            }
            system.debug('===fieldDetails==='+fieldDetails);
            return fieldDetails;
        }catch (Exception ex){NileException.logException(ex, recordId);return null;
                             } //End of catch
    }
         /**@@
    #Method Name   : retriveFieldsApiName
    #DESCRIPTION   : This method is used to get Field Api Name from Field Set for Lookup Record
    #Paramaters    : String
    #Return Type   : List<String>
    @@**/
    @AuraEnabled
    public static List<String> retriveFieldsApiName(String objectName){
        try{
            List<String> fieldApiNames = OpportunityUtil.retriveFieldsApiName(objectName);
            return fieldApiNames;    
        }catch (Exception ex){NileException.logException(ex);}return null;
    } // End Of Method - retriveFieldsApiName
        
         /**@@
        #Method Name   : getPicklistValues
        #DESCRIPTION   : This method is used to get picklist Values dynamically based on Object name and field name
        #Paramaters    : String, String
        #Return Type   : List<Map<String, String>>
    @@**/
    @AuraEnabled
    public static List<Map<String, String>> getPicklistValues(String objectName, String fieldName) {
        
        try {
            List<Map<String, String>> picklistOptions = OpportunityUtil.getPicklistValues(objectName, fieldName);
            return picklistOptions;
        } catch (Exception e) {NileException.logException(e);throw new AuraHandledException('Failed to getPicklistValues: ' + e.getMessage());
        }  
    } // End Of Method - getPicklistValues
    
         /**@@
        #Method Name   : updateOpportunity
        #DESCRIPTION   : This method is used to update Opportunity record
        #Paramaters    : Map<String, Object>, String
        #Return Type   : Opportunity
    @@**/
    @AuraEnabled
    public static Opportunity updateOpportunity(Map<String, Object> fieldValues, String recordId) {
        try {
            Opportunity opptoUpdate = new Opportunity(Id=recordId);
                        
            for (String fieldName : fieldValues.keySet()) {
                // Get the actual field type using Schema
                Schema.DisplayType fieldType = Schema.SObjectType.Opportunity.fields.getMap().get(fieldName).getDescribe().getType();
                
                // Convert value based on field type
                Object fieldValue = fieldValues.get(fieldName);
                system.debug(fieldType+'==fieldType=='+fieldValue+'==fieldValue==');
                system.debug(fieldValue+'--------------');
                
                switch on fieldType {
                    when DOUBLE, INTEGER {
                        // Handle numeric types
                        if (fieldValue instanceof String) {
                            opptoUpdate.put(fieldName, Double.valueOf(fieldValue));
                        } else if (fieldValue instanceof Decimal) {
                            opptoUpdate.put(fieldName, (Decimal)fieldValue);
                        }
                    }
                    when BOOLEAN {
                        // Handle boolean
                        if (fieldValue instanceof String) {
                            system.debug('fieldValue==boolean'+fieldValue);                            
                            opptoUpdate.put(fieldName, Boolean.valueOf(fieldValue));
                        } else {
                            opptoUpdate.put(fieldName, fieldValue);
                        }
                    }
                    when DATE {
                        // Handle date
                        if (fieldValue instanceof String) {
                            system.debug('fieldValue==date'+fieldValue);                            
                            opptoUpdate.put(fieldName, Date.valueOf((String)fieldValue));
                        }
                    }
                   /* when DATETIME {
                        // Handle datetime
                        if (fieldValue instanceof String) {
                            system.debug('fieldValue==time'+fieldValue);
                            oppCreate.put(fieldName, DateTime.valueOf((String)fieldValue));
                        }
                    }*/
                    when MULTIPICKLIST {
                        if (fieldValue instanceof List<Object>) {
                            // Convert List<Object> to List<String>
                            List<String> selectedValues = new List<String>();
                            for(Object val : (List<Object>)fieldValue) {
                                selectedValues.add(String.valueOf(val));
                            }
                            // Join the list with semicolons for multipicklist
                            opptoUpdate.put(fieldName, String.join(selectedValues, ';'));
                        }
                    }
                    when else {
                        // For other types, directly put the value
                        opptoUpdate.put(fieldName, fieldValue);
                    }
                }
            }
            
            // If no duplicates, insert the contact
            update opptoUpdate;
            return opptoUpdate;
            
        }catch (Exception ex){NileException.logException(ex, recordId);return null;
                             } //End of catch
    } // End Of Method - updateOpportunity
    
    /**@@
        #Method Name   : createApprovalRequest
        #DESCRIPTION   : This method is used to Create Approval Request 
        #Paramaters    : Id (OpportunityId)
        #Return Type   : Approval.ProcessSubmitRequest
    @@**/
    public static Approval.ProcessSubmitRequest createApprovalRequest(Id recordId) {
        try {
            // Create an approval request
            Approval.ProcessSubmitRequest approvalRequest = new Approval.ProcessSubmitRequest();
            
            // Set the required prop
            // erties
            approvalRequest.setObjectId(recordId);
            approvalRequest.setProcessDefinitionNameOrId('Opportunity_Approval_Process_v1');  
            return approvalRequest;
        }catch (Exception e) {NileException.logException(e, recordId);return null;
            }
    }//ENd OF Method createApprovalRequest
    
    
    /**@@
        #Method Name   : submitForApproval
        #DESCRIPTION   : This method is used to submitForApproval of Opportunity 
        #Paramaters    : Id (OpportunityId)
        #Return Type   : Approval.ProcessResult
    @@**/
    public static Approval.ProcessResult submitForApproval(Id recordId) {
        try {
            // Create and submit the approval request
            Approval.ProcessSubmitRequest req = createApprovalRequest(recordId);
            
            Approval.ProcessResult result = Approval.process(req);
            List<ProcessInstance> pi = [
                SELECT Id, Status, TargetObjectId
                FROM ProcessInstance
                WHERE TargetObjectId = :recordId
            ];
            System.debug('ProcessInstance status right after submit: ' + pi[0].Status + 'data'+pi[0]);
            System.debug('ProcessInstance records: ' + pi);

            return result;
            
        } catch (Exception e) {
            NileException.logException(e, recordId);
            return null;
        }
    }//END OF METHOD submitForApproval
    
    /**@@
    #Method Name   : oppSubmitforApproval
    #DESCRIPTION   : This method is used to submitForApproval of Opportunity 
    #Paramaters    : String (OpportunityId)
    #Return Type   : String
	@@**/
    @AuraEnabled
    public static ToastResponse oppSubmitforApproval(String recordId) {
        ToastResponse response = new ToastResponse();
        try {
            // Check if record is already in approval
            List<ProcessInstance> existingProcess = [
                SELECT Id, Status, TargetObjectId 
                FROM ProcessInstance 
                WHERE TargetObjectId = :recordId 
                AND Status IN ('Pending') 
                LIMIT 1
            ];
            
            if (!existingProcess.isEmpty()) {
                response.message = 'The Opportunity has already been submitted for technical approval and is currently in pending status.';
                response.variant = 'info'; // neutral info
                return response;
            }
            
            // Submit for approval
            Approval.ProcessResult res = submitForApproval(recordId);
            
            if (res == null) {
                response.message = 'An error occurred while submitting for approval. Please try again or contact your administrator.';
                response.variant = 'error';
                return response;
            }
            
            if (res.isSuccess()) {
                Opportunity op = [SELECT Id, Name, Type FROM Opportunity WHERE Id = :recordId];    
                Approval.unlock(op);
                response.message = 'Successfully submitted for approval.';
                response.variant = 'success';
            } else {
                String errorMessage = 'Error submitting for approval: ';
                if (res.getErrors() != null && !res.getErrors().isEmpty()) {
                    errorMessage += res.getErrors()[0].getMessage();
                } else {
                    errorMessage += 'Unknown error occurred.';
                }
                response.message = errorMessage;
                response.variant = 'error';
            }
        } catch (Exception ex) {
            NileException.logException(ex, recordId);
            response.message = 'Approval process exception: ' + ex.getMessage();
            response.variant = 'error';
        }
        return response;
    }//END OF METHOD oppSubmitforApproval
    
    public class ToastResponse {
        @AuraEnabled public String message { get; set; }
        @AuraEnabled public String variant { get; set; }
    }
        
    // Wrapper Class for Dynamic field list
    public class FieldDetail {
        @AuraEnabled public String label { get; set; }
        @AuraEnabled public String apiName { get; set; }
        @AuraEnabled public String value { get; set; }
        @AuraEnabled public String type { get; set; }
        @AuraEnabled public String referenceObjectName { get; set; }
        @AuraEnabled public String refObjectLabel { get; set; }
        @AuraEnabled public boolean required { get; set; }
        
        // Default constructor
        public FieldDetail() {}
    }
}