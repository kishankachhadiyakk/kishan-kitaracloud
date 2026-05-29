/**@@
#APEX CLASS NAME       :   BatchUpdateAccountActivitiesTest
#DESCRIPTION           :   This is test class for BatchUpdateAccountActivities (Apex Class).
@@**/
@isTest
public class BatchUpdateAccountActivitiesTest {
    
    @testSetup
    static void setupTestData() {
        Profile ADRProfile = [SELECT Id FROM Profile WHERE Name = 'ADR' LIMIT 1];
        User aeUser = DataFactory.createAeUser();
        
        User isrUser = new User(
            FirstName = 'Test',
            LastName = 'ISR User',
            Email = 'testisr@example.com',
            Username = 'testisr' + DateTime.now().getTime() + '@example.com',
            Alias = 'tisruser',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = ADRProfile.Id
        );
        insert isrUser;
        
        List<Account> testAccounts = new List<Account>();
        for (Integer i = 0; i < 5; i++) {
            Date startDate = Date.today().addDays(-30);
            Date endDate = Date.today().addDays(30);
            
            testAccounts.add(new Account(
                Name = 'Test Account ' + i,
                account6QA6sense__c = true,
                account6QAStartDate6sense__c = startDate,
                account6QAEndDate6sense__c = endDate,
                BillingPostalCode = '78753'
            ));
        }
        insert testAccounts;
        
        System.runAs(aeUser) {
            // Create AE activities - Events
            List<Event> aeEvents = new List<Event>();
            for (Account acc : testAccounts) {
                aeEvents.add(new Event(
                    Subject = 'Test AE Event',
                    ActivityDateTime = DateTime.now().addDays(-20),
                    DurationInMinutes = 60,
                    WhatId = acc.Id
                ));
                
                aeEvents.add(new Event(
                    Subject = 'Test AE Event Latest',
                    ActivityDateTime = DateTime.now().addDays(-5),
                    DurationInMinutes = 60,
                    WhatId = acc.Id
                ));
            }
            insert aeEvents;
            
            // Create AE tasks
            List<Task> aeTasks = new List<Task>();
            for (Account acc : testAccounts) {
                aeTasks.add(new Task(
                    Subject = 'Test AE Task',
                    ActivityDate = Date.today().addDays(-25),
                    WhatId = acc.Id
                ));
            }
            insert aeTasks;
        }
        
        // Create ISR activities
        System.runAs(isrUser) {
            
            List<Event> isrEvents = new List<Event>();
            for (Account acc : testAccounts) {
                isrEvents.add(new Event(
                    Subject = 'Test ISR Event',
                    ActivityDateTime = DateTime.now().addDays(-15),
                    DurationInMinutes = 60,
                    WhatId = acc.Id
                ));
                
                isrEvents.add(new Event(
                    Subject = 'Test ISR Event Latest',
                    ActivityDateTime = DateTime.now().addDays(-2),
                    DurationInMinutes = 60,
                    WhatId = acc.Id
                ));
            }
            insert isrEvents;
            
            List<Task> isrTasks = new List<Task>();
            for (Account acc : testAccounts) {
                isrTasks.add(new Task(
                    Subject = 'Test ISR Task',
                    ActivityDate = Date.today().addDays(-10),
                    WhatId = acc.Id
                ));
            }
            insert isrTasks;
        }
    }
    
    @isTest
    static void testBatchProcessing() {
        List<Account> accounts = [SELECT Id,account6QAStartDate6sense__c,account6QAEndDate6sense__c,X6QA_First_Activity_by_AE__c,X6QA_Last_Activity_by_AE__c,X6QA_First_Activity_by_ISR__c,X6QA_Last_Activity_by_ISR__c FROM Account WHERE account6QA6sense__c = true];
        
        List<Contact> contacts = new List<Contact>();
        for (Account acc : accounts) {
            contacts.add(new Contact(
                FirstName = 'Test',
                LastName = 'Contact',
                Email = 'test@example.com',
                AccountId = acc.Id
            ));
        }
        insert contacts;
        
        List<EmailMessage> emails = new List<EmailMessage>();
        for (Account acc : accounts) { 
            emails.add(new EmailMessage(
                Subject = 'Test Email',
                ToAddress = 'test@example.com',
                FromAddress = 'sender@example.com',
                Status = '3', 
                RelatedToId = acc.Id
            ));
        }
        insert emails;
        
        Test.startTest();
        
        BatchUpdateAccountActivities batch = new BatchUpdateAccountActivities();
        Database.executeBatch(batch, 10);
        
        Test.stopTest();
        
        List<Account> updatedAccounts = [
            SELECT Id, X6QA_First_Activity_by_AE__c, X6QA_Last_Activity_by_AE__c,
            X6QA_First_Activity_by_ISR__c, X6QA_Last_Activity_by_ISR__c
            FROM Account 
            WHERE account6QA6sense__c = true
        ];
        
        System.assertEquals(5, updatedAccounts.size(), 'All test accounts should be processed');
    }
    
}