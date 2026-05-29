@isTest
public class CampaignMemberTriggerTest {
    
    @TestSetup
    static void setupTestData() {
        
        User adrUser = DataFactory.createADRUser();
         System.runAs(adrUser) {
        Campaign testCampaign = new Campaign(
            Name = 'Test Campaign',
            IsActive = true,
            Meeting_Count__c = 0
        );
        insert testCampaign;
        
        Contact testContact = new Contact(
            FirstName = 'Test',
            LastName = 'Contact'
        );
        insert testContact;
        
        Lead testLead = new Lead(
            FirstName = 'Test',
            LastName = 'Lead',
            Company = 'Test Company'
        );
        insert testLead;
         }
    }
    
    @isTest
    static void testCampaignMemberInsert_WithQualifyingEvents() {
        Campaign camp = [SELECT Id, Meeting_Count__c FROM Campaign LIMIT 1];
        Contact cont = [SELECT Id FROM Contact LIMIT 1];
        User adrUser = [SELECT Id FROM User WHERE Email = 'rahul.padr@test.com' LIMIT 1];
        
        System.runAs(adrUser) {
            Event evt1 = new Event(
                WhoId = cont.Id,
                Subject = 'Discovery Call',
                Meeting_Type__c = 'Discovery / Intro Call',
                StartDateTime = System.now(),
                EndDateTime = System.now().addHours(1)
            );
            
            Event evt2 = new Event(
                WhoId = cont.Id,
                Subject = 'Another Discovery Call',
                Meeting_Type__c = 'Discovery / Intro Call',
                StartDateTime = System.now().addDays(1),
                EndDateTime = System.now().addDays(1).addHours(1)
            );
            
            insert new List<Event>{evt1, evt2};
        }
        
        Test.startTest();
        CampaignMember cm = new CampaignMember(
            CampaignId = camp.Id,
            ContactId = cont.Id,
            Status = 'Sent'
        );
        insert cm;
        Test.stopTest();
        
        Campaign updatedCamp = [SELECT Id, Meeting_Count__c FROM Campaign WHERE Id = :camp.Id];
        System.assertEquals(2, updatedCamp.Meeting_Count__c, 'Meeting count should be 2');
    }
    
    @isTest
    static void testCampaignMemberInsert_WithLead() {
        Campaign camp = [SELECT Id, Meeting_Count__c FROM Campaign LIMIT 1];
        Lead testLead = [SELECT Id FROM Lead LIMIT 1];
        User adrUser = [SELECT Id FROM User WHERE Email = 'rahul.padr@test.com' LIMIT 1];
        
        // Create event for Lead
        System.runAs(adrUser) {
            Event evt = new Event(
                WhoId = testLead.Id,
                Subject = 'Discovery Call',
                Meeting_Type__c = 'Discovery / Intro Call',
                StartDateTime = System.now(),
                EndDateTime = System.now().addHours(1)
            );
            insert evt;
        }
        
        Test.startTest();
        // Insert Campaign Member with Lead
        CampaignMember cm = new CampaignMember(
            CampaignId = camp.Id,
            LeadId = testLead.Id,
            Status = 'Sent'
        );
        insert cm;
        Test.stopTest();
        
        // Verify Meeting Count
        Campaign updatedCamp = [SELECT Id, Meeting_Count__c FROM Campaign WHERE Id = :camp.Id];
        System.assertEquals(1, updatedCamp.Meeting_Count__c, 'Meeting count should be 1 for Lead');
    }
    
    @isTest
    static void testCampaignMemberDelete() {
        Campaign camp = [SELECT Id, Meeting_Count__c FROM Campaign LIMIT 1];
        Contact cont = [SELECT Id FROM Contact LIMIT 1];
        User adrUser = [SELECT Id FROM User WHERE Email = 'rahul.padr@test.com' LIMIT 1];
        
        // Create event
        System.runAs(adrUser) {
            Event evt = new Event(
                WhoId = cont.Id,
                Subject = 'Discovery Call',
                Meeting_Type__c = 'Discovery / Intro Call',
                StartDateTime = System.now(),
                EndDateTime = System.now().addHours(1)
            );
            insert evt;
        }
        
        // Insert Campaign Member
        CampaignMember cm = new CampaignMember(
            CampaignId = camp.Id,
            ContactId = cont.Id,
            Status = 'Sent'
        );
        insert cm;
        
        // Verify count is 1
        Campaign campAfterInsert = [SELECT Id, Meeting_Count__c FROM Campaign WHERE Id = :camp.Id];
        System.assertEquals(1, campAfterInsert.Meeting_Count__c, 'Meeting count should be 1 after insert');
        
        Test.startTest();
        // Delete Campaign Member
        delete cm;
        Test.stopTest();
        
        // Verify count is reset to 0
        Campaign campAfterDelete = [SELECT Id, Meeting_Count__c FROM Campaign WHERE Id = :camp.Id];
        System.assertEquals(0, campAfterDelete.Meeting_Count__c, 'Meeting count should be 0 after delete');
    }
}