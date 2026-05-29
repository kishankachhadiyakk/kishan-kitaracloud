/**@@
#APEX CLASS NAME       :   AccountStateCompareControllerTest
#DESCRIPTION           :   This is test class for AccountStateCompareController (Apex Class).
@@**/
@isTest
public class AccountStateCompareControllerTest {
    
    @testSetup
    static void setupTestData() {
        
        User adminUser = createAdminUser();
        insert adminUser;
        System.runAs(adminUser) {
            // Create test Users
            User aeUser = DataFactory.createAeUser();
            
            User saUser = DataFactory.createSaUser();
            
            // Create test Accounts
            Account acc1 = DataFactory.createAccountUS();
            
            Account acc2 = DataFactory.createAccountJapan();
            
            Account acc3 = DataFactory.createAccountSA();
            
            // Create Territory Assignment for US
            //Territory_Assignment__c ta1 = DataFactory.createTerritoryAssignmentJapan(aeUser);
            Territory_Assignment__c ta1 = new Territory_Assignment__c(
                State_Province__c = 'DC',
                AE__c = aeUser.Id,
                SA__c = saUser.Id,
                Country__c = 'Japan'
            );
            insert ta1;
            // Create Territory Assignment for Japan
            //Territory_Assignment__c ta2 = DataFactory.createTerritoryAssignmentSA(aeUser);
            Territory_Assignment__c ta2 = new Territory_Assignment__c(
                State_Province__c = 'NJ',
                AE__c = aeUser.Id,
                SA__c = saUser.Id,
                Country__c = 'Saudi Arabia'
            );
            insert ta2;
            
            // Create Territory Assignment for Saudi Arabia
            //Territory_Assignment__c ta3 = DataFactory.createTerritoryAssignmentUS(aeUser);
            Territory_Assignment__c ta3 = new Territory_Assignment__c(
                State_Province__c = 'NJ',
                AE__c = aeUser.Id,
                SA__c = saUser.Id,
                Zip_Code_Split__c = 'NJ 1',
                Country__c = 'United States'
            );
            insert ta3;
            
            // Create test leads
            Lead lead1 = new Lead(
                FirstName = 'Test',
                LastName = 'Lead 1',
                Company = 'Test Company 1',
                PostalCode = '48001',
                State = 'MI',
                Country = 'United States',
                OwnerId = aeUser.Id, // Mismatch scenario
                LeadSource = 'Partner Registered',
                SA__c = UserInfo.getUserId(),
                ADR__c = UserInfo.getUserId()
            );
            insert lead1;
            
            // Create test leads
            Lead lead2 = new Lead(
                FirstName = 'Test 2',
                LastName = 'Lead Test 2',
                Company = 'Test Sez Company 2 ',
                PostalCode = '07001',
                State = 'NJ',
                Country = 'United States',
                OwnerId = aeUser.Id, // Mismatch scenario
                LeadSource = 'ADR Created',
                SA__c = UserInfo.getUserId(),
                ADR__c = UserInfo.getUserId()
            );
            insert lead2;
            
            Lead leadsa = new Lead(
                FirstName = 'Test',
                LastName = 'Lead 2',
                Company = 'Test Company 2',
                Country = 'Saudi Arabia',
                OwnerId = aeUser.Id // Wrong owner for Saudi Arabia
            );
            insert leadsa;
            
            Lead lead3 = new Lead(
                FirstName = 'Test 3',
                LastName = 'Lead 3',
                Company = 'Test Company 3',
                Country = 'Japan',
                OwnerId = aeUser.Id // Wrong owner for Saudi Arabia
            );
            insert lead3;
            
        }
        
    }
    
    private static User createAdminUser() {
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator'];
        return new User(
            Username = 'adminuser@testrunner.com',
            Email = 'admin@testrunner.com',
            FirstName = 'Admin',
            IsActive = true,
            LastName = 'User',
            ProfileId = adminProfile.Id,
            Alias = 'zoeg',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
            
        );
    }
    
    @isTest
    static void testSearchMismatchedAccounts() {
        Test.startTest();
        // Test for United States with no account type filter
        Map<String, Object> result = AccountStateCompareController.searchMismatchedAccounts('United States', 'MSP Account', '2025-01-12','2026-03-11', false, null, null, null, null);
        Map<String, Object> resultSaudiArabia = AccountStateCompareController.searchMismatchedAccounts('Saudi Arabia', null, '2025-01-12','2026-03-11', false, null, null, null, null);
        Map<String, Object> resultJapan = AccountStateCompareController.searchMismatchedAccounts('Japan', null, '2025-01-12','2026-03-11', false, null, null, null, null);        
        Test.stopTest(); 
    }
    
    @isTest
    static void testSearchMismatchedLead() {
        Test.startTest();
        Map<String, Object> resultLD = AccountStateCompareController.searchMismatchedLeads('United States', '2025-01-12','2026-03-11', false, 'Chat', null, null, null, null); 
        Map<String, Object> resultLD1 = AccountStateCompareController.searchMismatchedLeads('United States', '2025-01-12','2026-03-11', false, 'Partner Registered', null, null, null, null); 
        Map<String, Object> resultLD2 = AccountStateCompareController.searchMismatchedLeads('Japan', '2025-01-12','2026-03-11', false, 'Partner Registered', null, null, null, null); 
        Map<String, Object> resultLD3 = AccountStateCompareController.searchMismatchedLeads('Saudi Arabia', '2025-01-12','2026-03-11', false, 'Chat', null, null, null, null); 
        Test.stopTest();
    }
    
    @isTest
    static void testSearchMismatchedLead1() {
        Test.startTest();
        Map<String, Object> resultLD = AccountStateCompareController.searchMismatchedLeads('United States', '2025-01-12','2026-03-11',true, 'Chat', null, null, null, null); 
        
        Test.stopTest();
    }
    @isTest
    private static void testSearchMismatchedAccountsForUSState() {
        // Create a test user
        User testUser = new User(
            FirstName = 'Test',
            LastName = 'User',
            Email = 'testuser@example.com',
            Username = 'testuser@example.com.' + System.currentTimeMillis(),
            Alias = 'testusr',
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1].Id,
            TimeZoneSidKey = 'America/New_York',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert testUser;
        
        User saUser = [Select Id,Name From User where Name = 'Zoe Gum SA'];
        
        // Create a test territory assignment for CA
        Territory_Assignment__c ta = new Territory_Assignment__c(
            State_Province__c = 'CA',
            AE__c = testUser.Id,
            SA__c = saUser.Id,
            //ADR__c = testUser.Id,
            Country__c = 'United States',
            Zip_Code_Split__c = 'Northern California'
        );
        insert ta;
        
        // Create an account that falls under the 'else if' block condition
        Account testAccount = new Account(
            Name = 'Test Account US',
            BillingCountry = 'United States',
            BillingState = 'CA',
            Zip_Code_Split__c = 'Northern California',
            BillingPostalCode = '94102',
            Type = 'Standard Account', // Not MSP
            OwnerId = testUser.Id,
            ADR__c = saUser.Id
            
        );
        insert testAccount;
        
        testAccount.OwnerId = saUser.Id;
        update testAccount;
        
        // Call the method under test
        Test.startTest();
        Map<String, Object> result = AccountStateCompareController.searchMismatchedAccounts('United States', 'Standard Account', '2025-01-12','2026-03-11', false, null, null, null, null);
        Test.stopTest();
        
        // Assert that the result is returned successfully
        System.assertNotEquals(null, result);
    }
    @isTest
    private static void testSearchMismatchedAccountsForUSState1() {
        Test.startTest();
        Map<String, Object> result = AccountStateCompareController.searchMismatchedAccounts('United States', 'Standard Account', '2025-01-12','2026-03-11', true, null, null, null, null);
        Test.stopTest();
    } 
     @isTest
    private static void testSearchMismatchedAccountsForUSStateNJ13() {
                // Create an account that falls under the 'else if' block condition
        Account testAccount = new Account(
            Name = 'Test Account US',
            BillingCountry = 'United States',
            BillingState = 'CA', // Ensures this hits the 'else if' condition
            BillingPostalCode = '56677',
            Type = 'Standard Account'
        );
        insert testAccount;

        Test.startTest();
        Map<String, Object> result = AccountStateCompareController.searchMismatchedAccounts('United States', 'Standard Account','2025-01-12','2026-03-11', false, null, null, null, null);
        Test.stopTest();        
    }
    @isTest
    private static void testSearchMismatchedAccountsForUSStateNJ() {
        // Create a test user
        User testUser = new User(
            FirstName = 'Test',
            LastName = 'User',
            Email = 'testuser@example.com',
            Username = 'testuser@example.com.' + System.currentTimeMillis(),
            Alias = 'testusr',
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1].Id,
            TimeZoneSidKey = 'America/New_York',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert testUser;
        
        User saUser = [Select Id,Name From User where Name = 'Zoe Gum SA'];
        
        // Create a test territory assignment for CA
        Territory_Assignment__c ta = new Territory_Assignment__c(
            State_Province__c = 'NJ',
            AE__c = testUser.Id,
            SA__c = saUser.Id,
            //ADR__c = testUser.Id,
            Country__c = 'United States',
            Zip_Code_Split__c = 'NJ 1'
        );
        insert ta;
        
        // Create an account that falls under the 'else if' block condition
        Account testAccount = new Account(
            Name = 'Test Account US',
            BillingCountry = 'United States',
            BillingState = 'NJ', // Ensures this hits the 'else if' condition
            BillingPostalCode = '07001',
            Type = 'Standard Account', // Not MSP
            OwnerId = testUser.Id
        );
        insert testAccount;
        
        // Call the method under test
        Test.startTest();
        Map<String, Object> result = AccountStateCompareController.searchMismatchedAccounts('United States', 'Standard Account','2025-01-12','2026-03-11', false, null, null, null, null);
        Test.stopTest();
        
        // Assert that the result is returned successfully
        System.assertNotEquals(null, result);
    }
     @isTest
    private static void testSearchMismatchedAccountsForUSStateNJ12() {
         // Create an account that falls under the 'else if' block condition
        Account testAccount = new Account(
            Name = 'Test Account US',
            BillingCountry = 'United States',
            BillingState = 'NJ', // Ensures this hits the 'else if' condition
            BillingPostalCode = '5667',
            Type = 'Standard Account'
        );
        insert testAccount;
        
        // Call the method under test
        Test.startTest();
        Map<String, Object> result = AccountStateCompareController.searchMismatchedAccounts('United States', 'Standard Account','2025-01-12','2026-03-11', false, null, null, null, null);
        Test.stopTest();
    }
    @isTest
    private static void testSearchMismatchedAccountsForUSStateMSP() {
        // Create a test user
        User testUser = new User(
            FirstName = 'Test',
            LastName = 'User',
            Email = 'testuser@example.com',
            Username = 'testuser@example.com.' + System.currentTimeMillis(),
            Alias = 'testusr',
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1].Id,
            TimeZoneSidKey = 'America/New_York',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert testUser;
        
        User saUser = [Select Id,Name From User where Name = 'Zoe Gum SA'];
        
        // Create a test territory assignment for CA
        Territory_Assignment__c ta = new Territory_Assignment__c(
            State_Province__c = 'NJ',
            AE__c = testUser.Id,
            SA__c = saUser.Id,
            //ADR__c = testUser.Id,
            Country__c = 'United States',
            Zip_Code_Split__c = 'NJ 1'
        );
        insert ta;
        
        // Create an account that falls under the 'else if' block condition
        Account testAccount = new Account(
            Name = 'Test Account US',
            BillingCountry = 'United States',
            BillingState = 'NJ', // Ensures this hits the 'else if' condition
            BillingPostalCode = '07001',
            Type = 'MSP Account', 
            OwnerId = testUser.Id
        );
        insert testAccount;
        
        // Call the method under test
        Test.startTest();
        Map<String, Object> result = AccountStateCompareController.searchMismatchedAccounts('United States', 'MSP Account', '2025-01-12','2026-03-11', false, null, null, null, null);
        Test.stopTest();
        
        // Assert that the result is returned successfully
        System.assertNotEquals(null, result);
    }
    
    @isTest
    static void testSearchMismatchedLeadsForCA() {
        // Create test users
        User adminUser = [SELECT Id FROM User WHERE LastName = 'User' AND FirstName = 'Admin' LIMIT 1];
        
        System.runAs(adminUser) {
            // Get existing users from test setup
            User aeUser = [SELECT Id FROM User WHERE LastName = 'User' AND FirstName != 'Admin' LIMIT 1];
            User saUser = [SELECT Id FROM User WHERE LastName = 'Gum SA' LIMIT 1];
            
            // Create Territory Assignments for CA splits
            Territory_Assignment__c taCAN = new Territory_Assignment__c(
                State_Province__c = 'CA',
                AE__c = aeUser.Id,
                SA__c = saUser.Id,
                Country__c = 'United States',
                Zip_Code_Split__c = 'Northern California'
            );
            
            Territory_Assignment__c taCAS = new Territory_Assignment__c(
                State_Province__c = 'CA',
                AE__c = adminUser.Id, // Different user to detect mismatch
                SA__c = saUser.Id,
                Country__c = 'United States',
                Zip_Code_Split__c = 'Southern California'
            );
            
            insert new List<Territory_Assignment__c>{taCAN, taCAS};
                
                // Create test leads for CA
                Lead leadCAN = new Lead(
                    FirstName = 'Test CAN',
                    LastName = 'Lead CAN',
                    Company = 'Test Company CAN',
                    State = 'CA',
                    Country = 'United States',
                    Zip_Code_Split__c = 'Northern California',
                    OwnerId = adminUser.Id, // Mismatch scenario - should be aeUser
                    LeadSource = 'Partner Registered'
                );
            
            Lead leadCAS = new Lead(
                FirstName = 'Test CAS',
                LastName = 'Lead CAS',
                Company = 'Test Company CAS',
                State = 'CA',
                Country = 'United States',
                Zip_Code_Split__c = 'Southern California',
                //OwnerId = aeUser.Id, // Mismatch scenario - should be adminUser
                LeadSource = 'Partner Registered'
            );
            
            insert new List<Lead>{leadCAN, leadCAS};
                
                // Call the method under test
                Test.startTest();
            Map<String, Object> resultUS = AccountStateCompareController.searchMismatchedLeads('United States', '2025-01-12','2026-03-11', false, 'Partner Registered', null, null, null, null);
            Test.stopTest(); 
            
            // Assert the result
            System.assertNotEquals(null, resultUS, 'The result should not be null');
            
            List<Lead> mismatchedLeads = (List<Lead>)resultUS.get('mismatchedAccounts');
            System.debug('Mismatched Leads: ' + mismatchedLeads);
            
            // We should have at least the leads we created in the mismatched list
            System.assert(mismatchedLeads.size() >= 2, 'There should be at least 2 mismatched CA leads');
        }
    }
    
    @isTest
    static void testSearchMismatchedOpportunitiesForUS() {
        // Create admin user for running as
        User adminUser = [SELECT Id FROM User WHERE LastName = 'User' AND FirstName = 'Admin' LIMIT 1];
        
        System.runAs(adminUser) {
            // Get existing users from test setup
            User aeUser = [SELECT Id FROM User WHERE LastName = 'User' AND FirstName != 'Admin' LIMIT 1];
            User saUser = [SELECT Id FROM User WHERE LastName = 'Gum SA' LIMIT 1];
            
            // Create Territory Assignment for NJ
            Territory_Assignment__c taNJ = [Select Id,Name,State_Province__c,Country__c,Zip_Code_Split__c from Territory_Assignment__c where Country__c = 'United States' AND Zip_Code_Split__c = 'NJ 1'];
            
            // Create test account
            Account testAccount = DataFactory.createAccountUSNonPartner();
            
            // Create test opportunity with wrong owner (not matching territory assignment)
            Opportunity testOpp = DataFactory.createOpportunityForNj(testAccount);
            
            // Call the method under test
            Test.startTest();
            Map<String, Object> result = AccountStateCompareController.searchMismatchedOpportunities('US', '2025-01-12','2026-03-11', false, null, null, null, null);
            Test.stopTest();
            
            // Assert results
            System.assertNotEquals(null, result, 'The result should not be null');
            List<Opportunity> mismatchedOpps = (List<Opportunity>)result.get('mismatchedAccounts');
            System.debug('Mismatched Opportunities: ' + mismatchedOpps);
            System.assert(mismatchedOpps != null && mismatchedOpps.size() > 0, 'There should be at least one mismatched opportunity');
        }
    }
    
    @IsTest
    static void testUpdateLead() {
        Lead testLead = [Select Id From Lead Limit 1];
        User saUser = [Select Id,Name From User where Name = 'Zoe Gum SA' Limit 1];
        User aeUser = [Select Id,Name From User where Name = 'Zoe Gum' Limit 1];
        AccountStateCompareController.UpdateDataWrapper wrapperAE = new AccountStateCompareController.UpdateDataWrapper();
        wrapperAE.Id = testLead.Id;
        wrapperAE.newId = aeUser.Id; 
        wrapperAE.oldId = null;
        
        AccountStateCompareController.UpdateDataWrapper wrapperSA = new AccountStateCompareController.UpdateDataWrapper();
        wrapperSA.Id = testLead.Id;
        wrapperSA.newId = saUser.Id; 
        wrapperSA.oldId = null;
        
        // Serialize wrapper into JSON
        List<AccountStateCompareController.UpdateDataWrapper> wrapperList = new List<AccountStateCompareController.UpdateDataWrapper>{ wrapperAE };
            String jsonInput = JSON.serialize(wrapperList);
        
        List<AccountStateCompareController.UpdateDataWrapper> wrapperListSA = new List<AccountStateCompareController.UpdateDataWrapper>{ wrapperSA };
            String jsonInputSA = JSON.serialize(wrapperListSA);
        
        // Call the method
        Test.startTest();
        String result = AccountStateCompareController.updateLeadAE(jsonInput);
        String resultSA = AccountStateCompareController.updateLeadSA(jsonInputSA);
        String resultADR = AccountStateCompareController.updateLeadADR(jsonInputSA);
        String resultOwner = AccountStateCompareController.updateLeadOwners(jsonInputSA);
        Test.stopTest();
    }
    @isTest
    static void testGetLeadSourcePicklistValuesSuccess() {
        Test.startTest();
        List<Map<String, String>> result = AccountStateCompareController.getLeadSourcePicklistValues();
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Picklist values should not be null');
        System.assert(result.size() > 0, 'Picklist values list should not be empty');
        
        Boolean hasNoneOption = false;
        for (Map<String, String> entry : result) {
            if (entry.get('label') == '--None--' && entry.get('value') == '') {
                hasNoneOption = true;
                break;
            }
        }
        System.assert(hasNoneOption, 'The "--None--" option should be included');
        
        Schema.DescribeFieldResult fieldResult = Lead.LeadSource.getDescribe();
        List<Schema.PicklistEntry> picklistEntries = fieldResult.getPicklistValues();
        Integer activeCount = 0;
        for (Schema.PicklistEntry entry : picklistEntries) {
            if (entry.isActive()) {
                activeCount++;
            }
        }
    }
    @isTest
    static void testGetLeadSourcePicklistValuesException() {
        
        Test.startTest();
        List<Map<String, String>> result = AccountStateCompareController.getLeadSourcePicklistValues();
        Test.stopTest();
        System.assertNotEquals(null, result, 'Result should not be null even in error case');
    }
    
    @IsTest
    static void testUpdateAccount() {
        Account testAccount = [Select Id From Account Limit 1];
        User saUser = [Select Id,Name From User where Name = 'Zoe Gum SA' Limit 1];
        User aeUser = [Select Id,Name From User where Name = 'Zoe Gum' Limit 1];
        AccountStateCompareController.UpdateDataWrapper wrapperAE = new AccountStateCompareController.UpdateDataWrapper();
        wrapperAE.Id = testAccount.Id;
        wrapperAE.newId = aeUser.Id; 
        wrapperAE.oldId = null;
        
        AccountStateCompareController.UpdateDataWrapper wrapperSA = new AccountStateCompareController.UpdateDataWrapper();
        wrapperSA.Id = testAccount.Id;
        wrapperSA.newId = saUser.Id; 
        wrapperSA.oldId = null;
        
        List<AccountStateCompareController.UpdateDataWrapper> wrapperList = new List<AccountStateCompareController.UpdateDataWrapper>{ wrapperAE };
            String jsonInput = JSON.serialize(wrapperList);
        
        List<AccountStateCompareController.UpdateDataWrapper> wrapperListSA = new List<AccountStateCompareController.UpdateDataWrapper>{ wrapperSA };
            String jsonInputSA = JSON.serialize(wrapperListSA);
        
        Test.startTest();
        String result = AccountStateCompareController.updateAccountAE(jsonInput);
        String resultSA = AccountStateCompareController.updateAccountSA(jsonInputSA);
        String resultADR = AccountStateCompareController.updateAccountADR(jsonInputSA);
        String resultOwner = AccountStateCompareController.updateAccountOwners(jsonInputSA);
        Test.stopTest();
    }
    @IsTest
    static void testUpdateOpportunities12() {
        Test.startTest();
        String result = AccountStateCompareController.updateOpportunityAE(null);
        String result1 = AccountStateCompareController.updateOpportunityADR(null);
        String result2 = AccountStateCompareController.updateOpportunitySA(null);
        String result3 = AccountStateCompareController.updateOpportunityOwners(null);
        String result4 = AccountStateCompareController.updateAccountAE(null);
        String result5 = AccountStateCompareController.updateAccountADR(null);
        String result6 = AccountStateCompareController.updateAccountSA(null);
        String result7 = AccountStateCompareController.updateAccountOwners(null);
        String result8 = AccountStateCompareController.updateLeadAE(null);
        String result9 = AccountStateCompareController.updateLeadADR(null);
        String result10 = AccountStateCompareController.updateLeadSA(null);
        String result11 = AccountStateCompareController.updateLeadOwners(null);
        Test.stopTest();
    }
    
    @IsTest
    static void testUpdateOpportunities() {
        Account testAccount = [Select Id From Account Limit 1];
        Opportunity testOpportunity = DataFactory.createOpportunityForNj(testAccount);
        
        User saUser = [Select Id,Name From User where Name = 'Zoe Gum SA' Limit 1];
        User aeUser = [Select Id,Name From User where Name = 'Zoe Gum' Limit 1];
        AccountStateCompareController.UpdateDataWrapper wrapperAE = new AccountStateCompareController.UpdateDataWrapper();
        wrapperAE.Id = testOpportunity.Id;
        wrapperAE.newId = aeUser.Id; 
        wrapperAE.oldId = null;
        
        AccountStateCompareController.UpdateDataWrapper wrapperSA = new AccountStateCompareController.UpdateDataWrapper();
        wrapperSA.Id = testOpportunity.Id;
        wrapperSA.newId = saUser.Id; 
        wrapperSA.oldId = null;
        
        // Serialize wrapper into JSON
        List<AccountStateCompareController.UpdateDataWrapper> wrapperList = new List<AccountStateCompareController.UpdateDataWrapper>{ wrapperAE };
            String jsonInput = JSON.serialize(wrapperList);
        
        List<AccountStateCompareController.UpdateDataWrapper> wrapperListSA = new List<AccountStateCompareController.UpdateDataWrapper>{ wrapperSA };
            String jsonInputSA = JSON.serialize(wrapperListSA);
        
        // Call the method
        Test.startTest();
        String result = AccountStateCompareController.updateOpportunityAE(jsonInput);
        String resultSA = AccountStateCompareController.updateOpportunitySA(jsonInputSA);
        String resultADR = AccountStateCompareController.updateOpportunityADR(jsonInputSA);
        String resultOwner = AccountStateCompareController.updateOpportunityOwners(jsonInputSA);
        Test.stopTest();
    }
}