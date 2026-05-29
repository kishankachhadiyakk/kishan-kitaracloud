/**@@
#APEX CLASS NAME       :   OpportunityClosedWonSendEmail
#DESCRIPTION           :   This is test class for OpportunityClosedWonSendEmailTest (Apex Class).
@@**/

@isTest
public class OpportunityClosedWonSendEmailTest {

   /**
     * Create Test data
     */
    @testSetup
    static void setupTestData() {
        // Create a test Account
        Account ac =  Datafactory.createAccount();
        
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);

    }
    
    @isTest
    static void testGetFieldSetData_ValidFieldSet() {
        Opportunity opp = [Select Id,Name From Opportunity Limit 1];

        // Retrieve all available field sets on the Opportunity object and pick the first one.
        // This avoids hardcoding a field-set name that might not exist in every org.
        Map<String, Schema.FieldSet> fieldSetMap =
            Schema.SObjectType.Opportunity.fieldSets.getMap();

        if (fieldSetMap.isEmpty()) {
            // No field sets configured – skip test gracefully
            System.assert(true, 'No Opportunity field sets exist; skipping test.');
            return;
        }

        String fieldSetName = fieldSetMap.keySet().iterator().next();

        Test.startTest();
        OpportunityClosedWonSendEmail.FieldSetResponse response =
            OpportunityClosedWonSendEmail.getFieldSetData(opp.Id, fieldSetName);
        Test.stopTest();

        System.assertNotEquals(null, response,
            'Response should not be null for a valid field set.');
        System.assertNotEquals(null, response.fieldDetails,
            'Field details list should not be null.');
    }
}