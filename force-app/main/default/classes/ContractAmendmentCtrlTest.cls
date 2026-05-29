/**@@
#APEX CLASS NAME       :   ContractAmendmentCtrlTest
#DESCRIPTION           :   This is test class for ContractAmendmentCtrl (Apex Class).
@@**/
@IsTest
public class ContractAmendmentCtrlTest {

    private static final String FIELD_SET_NAME = 'Amendment';
    private static Id contractId;

    // ─────────────────────────────────────────────
    // Test Setup (Runs once)
    // ─────────────────────────────────────────────
    @TestSetup
    static void setupTestData() {
        Account acc = DataFactory.createAccount();

        Contract con = new Contract(
            AccountId = acc.Id,
            StartDate = Date.today(),
            ContractTerm = 12,
            Status = 'Draft'
        );
        insert con;

        contractId = con.Id;
    }

    // ─────────────────────────────────────────────
    // getFieldSetFields
    // ─────────────────────────────────────────────
    @IsTest
    static void testGetFieldSetFields() {
        Contract cont = [Select Id from Contract Limit 1];
        Test.startTest();
        List<ContractAmendmentCtrl.FieldWrapper> result =
            ContractAmendmentCtrl.getFieldSetFields(FIELD_SET_NAME, cont.Id);
        Test.stopTest();

        System.assertNotEquals(null, result);
        System.assert(result.size() > 0);
    }

    // ─────────────────────────────────────────────
    // updateContractFields (cover main logic)
    // ─────────────────────────────────────────────
    @IsTest
    static void testUpdateContractFields() {
        Contract cont = [Select Id from Contract Limit 1];
        Map<String, Object> fieldValues = new Map<String, Object>{
            'SBQQ__AmendmentStartDate__c'   => System.today().addDays(5),
                'Id' => cont.Id
        };

        Test.startTest();
        ContractAmendmentCtrl.updateContractFields(fieldValues, cont.Id);
        Test.stopTest();

        Contract con = [SELECT Description, StartDate FROM Contract WHERE Id = :cont.Id];

    }

    // ─────────────────────────────────────────────
    // Picklist values
    // ─────────────────────────────────────────────
    @IsTest
    static void testGetPicklistValues() {
        Test.startTest();
        List<ContractAmendmentCtrl.PicklistOption> options =
            ContractAmendmentCtrl.getPicklistValues('Contract', 'Status');
        Test.stopTest();

        System.assert(options.size() > 0);
    }

    // ─────────────────────────────────────────────
    // Retrieve Record
    // ─────────────────────────────────────────────
    @IsTest
    static void testRetrieveRecord() {
        Account acc = [Select Id from Account Limit 1];
        
        Test.startTest();
        SObject result =
            ContractAmendmentCtrl.retrieveNewCreatedRecord('Account', acc.Id);
        Test.stopTest();

        System.assertEquals(acc.Id, result.get('Id'));
    }

    // ─────────────────────────────────────────────
    // FieldWrapper coverage
    // ─────────────────────────────────────────────
    @IsTest
    static void testWrapper() {
        ContractAmendmentCtrl.FieldWrapper fw =
            new ContractAmendmentCtrl.FieldWrapper();

        fw.apiName = 'Status';
        fw.label   = 'Status';

        System.assertEquals('Status', fw.apiName);
    }
}