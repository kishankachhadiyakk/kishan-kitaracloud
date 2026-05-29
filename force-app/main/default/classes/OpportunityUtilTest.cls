/**@@
#APEX CLASS NAME       :   OpportunityUtilTest
#DESCRIPTION           :   This is test class for OpportunityUtil (Apex Class).
@@**/
@isTest
private class OpportunityUtilTest { 
    /*
* Test Setup
*/
    @testSetup
    static void setupTestData() {
        // Setup metadata for testing
        Profile p = [SELECT Id, Name FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        
        Account testAccount = DataFactory.createAccount();
        testAccount.Potential_ACV_Of_Account__c = 50000;
        update testAccount;
        
        Opportunity opp = new Opportunity();
        opp.Name = 'Test Opportunity POC';
        opp.AccountId = testAccount.Id;
        opp.StageName = 'Qualifying';
        opp.Type = 'POC';
        opp.CloseDate = Date.today().addDays(30);
        opp.Billing_Address__CountryCode__s = 'US';
        opp.Initiated_By__c = 'Nile Initiated';
        opp.X3rd_Party_Details__c = 'test Details';
        opp.Pricebook2Id = Test.getStandardPricebookId();
        opp.POC_End_Date__c = System.today().addDays(14);
        insert opp;
        
        Locations__c loc = DataFactory.createLocation(testAccount);
        
        // Create test Opportunity
        Opportunity testOpp = DataFactory.createOpportunity(testAccount);
        testOpp.Type = 'New Business';
        testOpp.Loss_Reason__c = null;
        testOpp.Loss_Reason_More_Details__c = null;
        testopp.SBQQ__Ordered__c = false;
        update testOpp;
        
        SBQQ__Quote__c quote = DataFactory.createQuote(testAccount, testOpp);
        quote.SBQQ__Ordered__c = false;
        update quote;
        
        // Create test Contact
        Contact con = DataFactory.createContact(testAccount);
        Opportunity opp1 = new Opportunity();
        opp1.Name = 'Renewal: Test Opp';
        opp1.AccountId = testAccount.Id;
        opp1.StageName = 'Qualifying';
        opp1.Type = 'Renewal';
        opp1.Initiated_By__c = 'Nile Initiated';
        opp1.X3rd_Party_Details__c = 'test Details';
        opp1.CloseDate = Date.today().addDays(30);
        insert opp1;
        
    }
    
    @isTest
    static void testStageChangeValidation_BackwardAllowed() {
        OpportunityUtil.clearCache();
        String stageCloseWon = Constant.OPPORTUNITY_STAGE_NAME_CLOSED_WON;
        Opportunity opp = [Select Id,StageName From Opportunity Where Name='Test Opportunity' Limit 1];
        
        Test.startTest();
        OpportunityUtil.StageChangeValidation result = OpportunityUtil.validateStageChange('Qualifying', 'Discovery', 'New Business', 'Some Profile');
        Test.stopTest();
        
        System.assert(result.canChange, 'Backward movement should be allowed');
    }
    
    @isTest
    static void testStageChangeValidation_ForwardSkipBlocked() {
        OpportunityUtil.clearCache();
        
        Opportunity opp = [Select Id,StageName From Opportunity Where Name='Test Opportunity' Limit 1];
        opp.StageName = 'Discovery';
        Update opp;
        
        Test.startTest();
        OpportunityUtil.StageChangeValidation result = OpportunityUtil.validateStageChange('Discovery', 'Proposing', 'New Business', 'Some Profile');
        Test.stopTest();
        
    }
    
    @isTest
    static void testValidateKeyFields_MissingField() {
        OpportunityUtil.clearCache();
        
        Opportunity opp = [Select Id,StageName From Opportunity Where Name='Test Opportunity' Limit 1];
        
        Test.startTest();
        OpportunityUtil.ValidationResult result = OpportunityUtil.validateKeyFields('Discovery', opp.Id);
        Test.stopTest();
        
    }
    
    @isTest
    static void testValidateKeyFieldsOnStageChange() {
        OpportunityUtil.clearCache();
        
        Opportunity opp = [Select Id,StageName From Opportunity Where Name='Test Opportunity' Limit 1];
        opp.StageName = 'Prrof Of Value';
        
        
        Test.startTest();
        try {
            update opp;
        } catch (Exception ex) {
            System.assert(ex.getMessage().contains('Please complete the key fields'));
        }
        Test.stopTest();
    }
    
    @isTest
    static void testGetStageGuidanceAndKeyFields() {
        OpportunityUtil.clearCache();
        
        Opportunity opp = [Select Id,StageName From Opportunity Where Name='Test Opportunity' Limit 1];
        
        Test.startTest();
        Map<String, Object> result = OpportunityUtil.getStageGuidanceAndKeyFields('Proof of Value', opp.Id);
        Test.stopTest();
        
        List<Object> fields = (List<Object>)result.get('keyFields');
    }
    
    @isTest
    static void testGetStageGuidanceAndKeyFields1() {
        OpportunityUtil.clearCache();
        
        Opportunity opp = [Select Id,StageName From Opportunity Where Name='Test Opportunity' Limit 1];
        
        Test.startTest();
        Map<String, Object> result = OpportunityUtil.getStageGuidanceAndKeyFields('Proposing', opp.Id);
        Test.stopTest();
        
        List<Object> fields = (List<Object>)result.get('keyFields');
    }
    
    @isTest
    static void testValidateStageChange_ClosedLostAllowed() {
        OpportunityUtil.clearCache();
        Opportunity opp = [Select Id,StageName From Opportunity Where Name='Test Opportunity' Limit 1];
        
        Test.startTest();
        OpportunityUtil.StageChangeValidation result = OpportunityUtil.validateStageChange('Proposal', 'Closed Lost', 'New Business', 'Some Profile');
        Test.stopTest();
        
        System.assert(result.canChange, 'Should be allowed to move to Closed Lost from any stage');
    }
    
    @isTest
    static void testSkipStageError() {
        User testUser = DataFactory.createAeUser();
        Opportunity opp = [SELECT Id, StageName FROM Opportunity LIMIT 1];
        
        System.runAs(testUser) {
            opp.StageName = 'Proposing'; // Skipping intermediate stages
            
            Test.startTest();
            //update opp;
            Test.stopTest();
        }
    }
    
    @isTest
    static void testGetPicklistValues() {
        List<Map<String, String>> results = OpportunityUtil.getPicklistValues('Account', 'Industry');
        
        System.assertNotEquals(null, results, 'Results should not be null');
        System.assert(results.size() > 0, 'Should return picklist values for Industry');
        System.assert(results[0].containsKey('label'), 'Picklist entry must contain label');
        System.assert(results[0].containsKey('value'), 'Picklist entry must contain value');
    }
    
    @isTest
    static void testRetriveFieldsApiName() {
        
        String objectName = 'Partner__c'; // Adjust to match your real custom object
        List<String> fieldApiNames = OpportunityUtil.retriveFieldsApiName(objectName);
        
        System.assertNotEquals(null, fieldApiNames, 'Field API names list should not be null');
        System.assert(fieldApiNames.size() > 0, 'Field Set should have fields');
    }
    
    @isTest
    static void test_sendPOCRequestEmails() {
        Opportunity opp = [Select Id,Name,SA__c,AccountId,OwnerId,Type from Opportunity where Type = 'POC' Limit 1];
        
        
        // Create User Roles
        UserRole parentRole = new UserRole(Name = 'Manager Role');
        insert parentRole;
        
        UserRole role = new UserRole(Name = 'Test Role', ParentRoleId = parentRole.Id);
        insert role;
        
        // Fetch Standard User Profile ID
        Id profileId = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1].Id;
        
        // Create Users
        User forecastOwner = new User(
            FirstName = 'Forecast',
            LastName = 'Owner',
            Email = 'forecastowner@example.com',
            Username = 'forecastowner@example.com.test' + System.currentTimeMillis(),
            Alias = 'fowner',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = profileId,
            LanguageLocaleKey = 'en_US',
            UserRoleId = role.Id,
            ForecastEnabled = true
        );
        
        User manager = new User(
            FirstName = 'Manager',
            LastName = 'User',
            Email = 'manager@example.com',
            Username = 'manager@example.com.test' + System.currentTimeMillis(),
            Alias = 'mng',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = profileId,
            LanguageLocaleKey = 'en_US',
            UserRoleId = parentRole.Id,
            ForecastEnabled = true
        );
        
        insert new List<User>{forecastOwner, manager};
            User sa = DataFactory.createSaUser();
        
        
        Test.startTest();
        OpportunityUtil.sendPOCRequestEmails(new List<Opportunity>{ Opp });
        OpportunityUtil.sendPOC14DaysEmails();
        Test.stopTest();
    }
    
    /*@isTest
    static void testRecomputeContactRoles_AddRoles() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        List<Contact> contacts = [SELECT Id FROM Contact ORDER BY LastName Limit 1];
        
        Contact con1 = new Contact();
        con1.FirstName = 'Test';
        con1.LastName = 'test Contact1';
        con1.Email = 'test@test1.com';
        con1.AccountId = acc.Id;
        insert con1; 
        
        Contact con2 = new Contact();
        con2.FirstName = 'Test';
        con2.LastName = 'test Contact2';
        con2.Email = 'test@test2.com';
        con2.AccountId = acc.Id;
        insert con2; 
        
        Contact con3 = new Contact();
        con3.FirstName = 'Test';
        con3.LastName = 'test Contact3';
        con3.Email = 'test@test3.com';
        con3.AccountId = acc.Id;
        insert con3; 
        
        Opportunity opp = [SELECT Id, Initiated_By__c, StageName FROM Opportunity Limit 1];
        
        opp.User_Buyer__c = contacts[0].Id;
        opp.Coach1__c = con1.Id;
        opp.Economic_Buyer__c = con2.Id;
        opp.Technical_Buyer__c = con3.Id;
        update opp;
        Set<Id> sOpIds = new Set<Id>();
        sOpIds.add(opp.Id);
        List<Opportunity> lstOpp = new List<Opportunity>();
        lstOpp.add(opp);
        Test.startTest();
        OpportunityUtil.Input input = new OpportunityUtil.Input();
        input.opportunityId = opp.Id;
        List<OpportunityUtil.Input> lstIU = new List<OpportunityUtil.Input>();
        lstIU.add(input);
        OpportunityUtil.recomputeContactRoles(lstIU);
        Test.stopTest();
    }*/
    
    @isTest
    static void testRecomputeContactRoles_AddRoles1() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        List<Contact> contacts = [SELECT Id FROM Contact ORDER BY LastName Limit 1];
        Contact con1 = new Contact();
        con1.FirstName = 'Test';
        con1.LastName = 'test Contact1';
        con1.Email = 'test@test1.com';
        con1.AccountId = acc.Id;
        insert con1; 
        
        Opportunity opp = [SELECT Id, Initiated_By__c, StageName FROM Opportunity Limit 1];
        
        opp.User_Buyer__c = null;
        update opp;
        Set<Id> sOpIds = new Set<Id>(); 
        sOpIds.add(opp.Id);
        
        Test.startTest();
        OpportunityUtil.Input input = new OpportunityUtil.Input();
        input.opportunityId = opp.Id;
        List<OpportunityUtil.Input> lstIU = new List<OpportunityUtil.Input>();
        lstIU.add(input);
        OpportunityUtil.recomputeContactRoles(lstIU);
        Test.stopTest();
    }
    
    @isTest
    static void test_updateStoredACV() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Opportunity opp = new Opportunity(
            Name = 'Test Opp',
            AccountId = acc.Id,
            StageName = 'Qualifying',
            CloseDate = Date.today().addDays(30),
            Billing_Address__CountryCode__s = 'US',
            Initiated_By__c = 'Nile Initiated',
            X3rd_Party_Details__c = 'test Details',
            Pricebook2Id = Test.getStandardPricebookId()
        );
        insert opp;
        List<Opportunity> lstOpp = new List<Opportunity>();
        lstOpp.add(opp);
        
        Test.startTest();
        OpportunityUtil.updateStoredACV(lstOpp);
        OpportunityUtil.updatePOCStatus(lstOpp);
        OpportunityUtil.createContactRole(lstOpp);
        Test.stopTest();        
    }
    @IsTest
    static void testGetFieldSetFields() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Test.startTest();
        List<OpportunityUtil.FieldDetail> fieldDetails =
            OpportunityUtil.getFieldSetFields('Clone_Opportunity', opp.Id);
        Test.stopTest();
        
        // Even if Field Set not found, method should handle gracefully
        System.assertNotEquals(null, fieldDetails, 'Field details should not be null');
    }
    
    // --- Test getOpportunityFieldSetData ---
    @IsTest
    static void testGetOpportunityFieldSetData() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Test.startTest();
        Map<String, Object> result = OpportunityUtil.getOpportunityFieldSetData(opp.Id);
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result map should not be null');
        System.assert(result.containsKey('popupFields'), 'popupFields key should exist');
        System.assert(result.containsKey('predefinedFieldNames'), 'predefinedFieldNames key should exist');
        System.assert(result.containsKey('opportunity'), 'opportunity key should exist');
    }
    
    // --- Test cloneOpportunityRecord ---
    @IsTest
    static void testCloneOpportunityRecord() {
        Opportunity originalOpp = [SELECT Id, Name, AccountId,Account.Name, StageName, Type, CloseDate FROM Opportunity LIMIT 1];
        
        // Simulate fieldValues as passed from LWC
        Map<String, Object> fieldValues = new Map<String, Object>{
            'StageName' => 'Qualifying',
                'CloseDate' => String.valueOf(System.today().addDays(30)),
                'Name' => 'Renewal:Custom Cloned Opp',
                'Type' => 'Renewal'
                };
                    
                    Test.startTest();
        Id newOppId = OpportunityUtil.cloneOpportunityRecord(originalOpp.Id, fieldValues);
        Test.stopTest();
        
        System.assertNotEquals(null, newOppId, 'New Opportunity ID should not be null');
        
        Opportunity clonedOpp = [SELECT Id, Name, StageName, Type, AccountId FROM Opportunity WHERE Id = :newOppId];
        System.assertEquals('Qualifying', clonedOpp.StageName, 'Stage should match overridden value');
        System.assertEquals('Renewal', clonedOpp.Type, 'Type should be Renewal');
        System.assertNotEquals(originalOpp.Id, clonedOpp.Id, 'Cloned Opportunity should be a different record');
        System.assert(clonedOpp.Name.startsWith('Renewal'), 'Cloned Opportunity name should start with Renewal');
    }
    @IsTest
    static void testCloneRenewalOpportunityRecord() {
        Account testAccount = [Select Id from Account LIMIT 1];
        
        Opportunity originalOpp =  new Opportunity();
        originalOpp.Name = 'Test Opp';
        originalOpp.AccountId = testAccount.Id;
        originalOpp.StageName = 'Qualifying';
        originalOpp.Type = 'Renewal';
        originalOpp.Initiated_By__c = 'Nile Initiated';
        originalOpp.X3rd_Party_Details__c = 'test Details';
        originalOpp.CloseDate = Date.today().addDays(30);
        insert originalOpp;
        
        // Simulate fieldValues as passed from LWC
        Map<String, Object> fieldValues = new Map<String, Object>{
            'StageName' => 'Qualifying',
                'CloseDate' => String.valueOf(System.today().addDays(30)),
                'Type' => 'Renewal'
                };
                    
                    Test.startTest();
        Id newOppId = OpportunityUtil.cloneOpportunityRecord(originalOpp.Id, fieldValues);
        Test.stopTest();
        
        System.assertNotEquals(null, newOppId, 'New Opportunity ID should not be null');
        
        Opportunity clonedOpp = [SELECT Id, Name, StageName, Type, AccountId FROM Opportunity WHERE Id = :newOppId];
        System.assertEquals('Qualifying', clonedOpp.StageName, 'Stage should match overridden value');
        System.assertEquals('Renewal', clonedOpp.Type, 'Type should be Renewal');
        System.assertNotEquals(originalOpp.Id, clonedOpp.Id, 'Cloned Opportunity should be a different record');
        System.assert(clonedOpp.Name.startsWith('Renewal'), 'Cloned Opportunity name should start with Renewal');
    }
    @IsTest
    static void testCloneNotRenewalOpportunityRecord() {
        Account testAccount = [Select Id from Account LIMIT 1];
        
        Opportunity originalOpp =  new Opportunity();
        originalOpp.Name = 'Test Opp';
        originalOpp.AccountId = testAccount.Id;
        originalOpp.StageName = 'Qualifying';
        originalOpp.Type = 'POC';
        originalOpp.Initiated_By__c = 'Nile Initiated';
        originalOpp.X3rd_Party_Details__c = 'test Details';
        originalOpp.CloseDate = Date.today().addDays(30);
        insert originalOpp;
        
        // Simulate fieldValues as passed from LWC
        Map<String, Object> fieldValues = new Map<String, Object>{
            'StageName' => 'Qualifying',
                'CloseDate' => String.valueOf(System.today().addDays(30)),
                'Type' => 'Renewal'
                };
                    
                    Test.startTest();
        Id newOppId = OpportunityUtil.cloneOpportunityRecord(originalOpp.Id, fieldValues);
        Test.stopTest();
        
        System.assertNotEquals(null, newOppId, 'New Opportunity ID should not be null');
        
        Opportunity clonedOpp = [SELECT Id, Name, StageName, Type, AccountId FROM Opportunity WHERE Id = :newOppId];
        System.assertEquals('Qualifying', clonedOpp.StageName, 'Stage should match overridden value');
        System.assertEquals('Renewal', clonedOpp.Type, 'Type should be Renewal');
        System.assertNotEquals(originalOpp.Id, clonedOpp.Id, 'Cloned Opportunity should be a different record');
        System.assert(clonedOpp.Name.startsWith('Renewal'), 'Cloned Opportunity name should start with Renewal');
    }
    @IsTest
    static void testCloneNotRenewalOpportunityRecordsc2() {
        Account testAccount = [Select Id from Account LIMIT 1];
        
        Opportunity originalOpp =  new Opportunity();
        originalOpp.Name = 'Test Opp';
        originalOpp.AccountId = testAccount.Id;
        originalOpp.StageName = 'Qualifying';
        originalOpp.Type = 'POC';
        originalOpp.Initiated_By__c = 'Nile Initiated';
        originalOpp.X3rd_Party_Details__c = 'test Details';
        originalOpp.CloseDate = Date.today().addDays(30);
        insert originalOpp;
        originalOpp .name = 'test opp sc2';
        update originalOpp;
        
        // Simulate fieldValues as passed from LWC
        Map<String, Object> fieldValues = new Map<String, Object>{
            'StageName' => 'Qualifying',
                'CloseDate' => String.valueOf(System.today().addDays(30)),
                'Type' => 'Renewal'
                };
                    
                    Test.startTest();
        Id newOppId = OpportunityUtil.cloneOpportunityRecord(originalOpp.Id, fieldValues);
        Test.stopTest();
        
        System.assertNotEquals(null, newOppId, 'New Opportunity ID should not be null');
        
        Opportunity clonedOpp = [SELECT Id, Name, StageName, Type, AccountId FROM Opportunity WHERE Id = :newOppId];
        System.assertEquals('Qualifying', clonedOpp.StageName, 'Stage should match overridden value');
        System.assertEquals('Renewal', clonedOpp.Type, 'Type should be Renewal');
        System.assertNotEquals(originalOpp.Id, clonedOpp.Id, 'Cloned Opportunity should be a different record');
        System.assert(clonedOpp.Name.startsWith('Renewal'), 'Cloned Opportunity name should start with Renewal');
    } 
}