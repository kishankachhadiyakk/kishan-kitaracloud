public class OpportunityContactRoleUpdater {
    /*public class Input {
        @InvocableVariable(required=true)
        public Id opportunityId;
    }

    @InvocableMethod(label='Recompute Contact Roles from Opportunities' description='Recomputes Contact.Contact_Role__c for contacts referenced by given Opportunities')
    public static void recomputeRoles(List<Input> inputs) {
        try {
            if (inputs == null || inputs.isEmpty()) return;
            
            Set<Id> oppIds = new Set<Id>();
            for (Input inpt : inputs) {
                if (inpt != null && inpt.opportunityId != null) {
                    oppIds.add(inpt.opportunityId);
                }
            }
            
            if (!oppIds.isEmpty()) {
                //OpportunityUtil.recomputeContactRoles(oppIds);
            }
                        
        } catch (Exception e) { NileException.logException(e, inputs[0].opportunityId); 
        }
    }*/
}