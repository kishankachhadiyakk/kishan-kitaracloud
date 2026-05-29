/**
 * ContractAmendmentCtrl
 * ---------------------
 * Apex controller for the contractAmendmentLwc Lightning Web Component.
 *
 * Mirrors the pattern used in AccountCreateOpportunityCtrl but targets
 * the Contract object and the "Amendment" field-set.
 */
public with sharing class ContractAmendmentCtrl {

    // ─────────────────────────────────────────────────────────────────────────
    // 1.  getFieldSetFields
    //     Returns field metadata + current values from the Contract record.
    // ─────────────────────────────────────────────────────────────────────────
    @AuraEnabled(cacheable=false)
    public static List<FieldWrapper> getFieldSetFields(String fieldSetName, Id recordId) {

        List<FieldWrapper> fieldWrappers = new List<FieldWrapper>();

        // Retrieve the field-set from Contract
        Schema.SObjectType contractType         = Schema.getGlobalDescribe().get('Contract');
        Schema.DescribeSObjectResult contractDesc = contractType.getDescribe();
        Map<String, Schema.FieldSet> fieldSetMap  = contractDesc.fieldSets.getMap();

        if (!fieldSetMap.containsKey(fieldSetName)) {
            throw new AuraHandledException(
                'Field Set "' + fieldSetName + '" not found on Contract object.'
            );
        }

        Schema.FieldSet fieldSet = fieldSetMap.get(fieldSetName);

        // Build SOQL to fetch current values
        Set<String> fieldApiNames = new Set<String>();
        for (Schema.FieldSetMember fsm : fieldSet.getFields()) {
            fieldApiNames.add(fsm.getFieldPath());
        }
        // Always include AccountId so we can display the account name
        fieldApiNames.add('AccountId');
        fieldApiNames.add('Account.Name');

        String soql = 'SELECT ' + String.join(new List<String>(fieldApiNames), ',')
                    + ' FROM Contract WHERE Id = :recordId LIMIT 1';

        Contract contractRecord;
        try {
            contractRecord = (Contract) Database.query(soql);
        } catch (Exception e) {
            throw new AuraHandledException('Error querying Contract: ' + e.getMessage());
        }

        Map<String, Schema.SObjectField> fieldMap = contractDesc.fields.getMap();

        for (Schema.FieldSetMember fsm : fieldSet.getFields()) {
            String apiName = fsm.getFieldPath();
            Schema.DescribeFieldResult dfr = fieldMap.get(apiName).getDescribe();

            FieldWrapper fw      = new FieldWrapper();
            fw.apiName           = apiName;
            fw.label             = dfr.getLabel();
            fw.type              = String.valueOf(dfr.getType());
            fw.required          = (fsm.getDBRequired() || fsm.getRequired());

            // Current value from the record
            Object rawValue = contractRecord.get(apiName);
            fw.value = rawValue != null ? String.valueOf(rawValue) : null;

            // Account name (for read-only display)
            if (apiName == 'AccountId' && contractRecord.Account != null) {
                fw.accountName = contractRecord.Account.Name;
            }

            // Reference (Lookup) metadata
            if (dfr.getType() == Schema.DisplayType.REFERENCE) {
                List<Schema.SObjectType> refTypes = dfr.getReferenceTo();
                if (!refTypes.isEmpty()) {
                    fw.referenceObjectName = refTypes[0].getDescribe().getName();
                    fw.refObjectLabel      = refTypes[0].getDescribe().getLabel();
                }
            }

            fieldWrappers.add(fw);
        }

        return fieldWrappers;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 2.  updateContractFields
    //     Updates the Contract record with the provided field values, then
    //     the LWC redirects to SBQQ__AmendContract VF page.
    // ─────────────────────────────────────────────────────────────────────────
    @AuraEnabled
    public static void updateContractFields(Map<String, Object> fieldValues, Id recordId) {
        try {
            Contract contractToUpdate = new Contract(Id = recordId);

            Map<String, Schema.SObjectField> fieldMap =
                Schema.getGlobalDescribe().get('Contract').getDescribe().fields.getMap();

            for (String apiName : fieldValues.keySet()) {
                if (!fieldMap.containsKey(apiName)) { continue; }

                Schema.DescribeFieldResult dfr = fieldMap.get(apiName).getDescribe();
                Object rawValue = fieldValues.get(apiName);

                if (rawValue == null || String.valueOf(rawValue) == '') {
                    contractToUpdate.put(apiName, null);
                    continue;
                }

                String strVal = String.valueOf(rawValue);

                switch on String.valueOf(dfr.getType()) {
                    when 'BOOLEAN' {
                        contractToUpdate.put(apiName, Boolean.valueOf(strVal));
                    }
                    when 'DOUBLE', 'INTEGER', 'CURRENCY', 'PERCENT' {
                        contractToUpdate.put(apiName, Decimal.valueOf(strVal));
                    }
                    when 'DATE' {
                        contractToUpdate.put(apiName, Date.valueOf(strVal));
                    }
                    when 'DATETIME' {
                        contractToUpdate.put(apiName, DateTime.valueOf(strVal));
                    }
                    when else {
                        contractToUpdate.put(apiName, strVal);
                    }
                }
            }

            update contractToUpdate;

        } catch (DmlException dmlEx) {
            throw new AuraHandledException(dmlEx.getDmlMessage(0));
        } catch (Exception e) {
            throw new AuraHandledException('Error updating Contract: ' + e.getMessage());
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 3.  getPicklistValues
    //     Returns picklist options for a given object + field.
    // ─────────────────────────────────────────────────────────────────────────
    @AuraEnabled(cacheable=true)
    public static List<PicklistOption> getPicklistValues(String objectName, String fieldName) {
        List<PicklistOption> options = new List<PicklistOption>();

        Schema.DescribeFieldResult dfr =
            Schema.getGlobalDescribe()
                  .get(objectName)
                  .getDescribe()
                  .fields.getMap()
                  .get(fieldName)
                  .getDescribe();

        for (Schema.PicklistEntry entry : dfr.getPicklistValues()) {
            if (entry.isActive()) {
                options.add(new PicklistOption(entry.getLabel(), entry.getValue()));
            }
        }
        return options;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 4.  retrieveFieldsApiName
    //     Returns field API names for a given object (used in lookup quick-create).
    // ─────────────────────────────────────────────────────────────────────────
    @AuraEnabled(cacheable=true)
    public static List<String> retrieveFieldsApiName(String objectName) {
        List<String> fieldApiNames = new List<String>();
        Map<String, Schema.SObjectField> fieldMap =
            Schema.getGlobalDescribe().get(objectName).getDescribe().fields.getMap();

        for (String fieldName : fieldMap.keySet()) {
            Schema.DescribeFieldResult dfr = fieldMap.get(fieldName).getDescribe();
            if (dfr.isCreateable() && !dfr.isNillable() == false) {
                fieldApiNames.add(fieldName);
            }
        }
        return fieldApiNames;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 5.  retrieveNewCreatedRecord
    //     Returns the newly created lookup record (for quick-create modal).
    // ─────────────────────────────────────────────────────────────────────────
    @AuraEnabled(cacheable=false)
    public static SObject retrieveNewCreatedRecord(String objectName, Id recordId) {
        String soql = 'SELECT Id, Name FROM ' + objectName + ' WHERE Id = :recordId LIMIT 1';
        List<SObject> records = Database.query(soql);
        return records.isEmpty() ? null : records[0];
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Inner wrapper classes
    // ─────────────────────────────────────────────────────────────────────────
    public class FieldWrapper {
        @AuraEnabled public String  apiName;
        @AuraEnabled public String  label;
        @AuraEnabled public String  type;
        @AuraEnabled public String  value;
        @AuraEnabled public Boolean required;
        @AuraEnabled public String  referenceObjectName;
        @AuraEnabled public String  refObjectLabel;
        @AuraEnabled public String  accountName;
    }

    public class PicklistOption {
        @AuraEnabled public String label;
        @AuraEnabled public String value;

        public PicklistOption(String label, String value) {
            this.label = label;
            this.value = value;
        }
    }
}