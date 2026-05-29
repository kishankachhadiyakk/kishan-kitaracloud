/**@@
#APEX CLASS NAME       :   NoteUtilTest
#DESCRIPTION           :   This is test class for NoteUtil (Apex Class).
@@**/
@isTest
public class NoteUtilTest {
    
    @TestSetup
    static void setupData() {
        User testUser = DataFactory.createADRUser();
        System.runAs(testUser) {
            Account testAccount = DataFactory.createAccount();
            Opportunity testOpp = DataFactory.createOpportunity(testAccount);
        }
    }
    
    @isTest
    static void testGetNotes() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        User adrUser = [SELECT Id,email FROM User WHERE Profile.Name = 'ADR' and  IsActive = true LIMIT 1];
        
        Note__c noteRecord;
        System.runAs(adrUser) {
            noteRecord = new Note__c(
                Name = 'Test Note',
                Description__c = 'Test Description',
                Opportunity__c = opp.Id
            );
            insert noteRecord;
        }
        
        Test.startTest();
        List<Note__c> notes = NoteUtil.getNotes(opp.Id, 'Test');
        Test.stopTest();
        
        System.assertNotEquals(0, notes.size(), 'Expected at least one note returned');
        System.assertEquals('Test Note', notes[0].Name, 'Note name should match');
    }
    
    @isTest
    static void testSendEmail() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        User adrUser = [
            SELECT Id, Email 
            FROM User 
            WHERE Profile.Name = 'ADR' 
            AND IsActive = true 
            AND Email != null
            LIMIT 1
        ];
        
        Id noteId;
        System.runAs(adrUser) {
            Note__c noteRecord = new Note__c(
                Name = 'Email Test Note',
                Description__c = 'Email Test Description',
                Opportunity__c = opp.Id
            );
            insert noteRecord;
            noteId = noteRecord.Id;
        }
        
         List<String> extraEmails = new List<String>{
            'rgtest@test.com'
        };
        
        Test.startTest();
        NoteUtil.sendEmail(
            new List<Id>{ noteId },
            new List<Id>{ adrUser.Id }, extraEmails
        );
        Test.stopTest();
    }
    
    @isTest
    static void testGetUsersForLookup_NoMetadata() {
        
        Test.startTest();
        NoteUtil.UsersWithMeta result =
            NoteUtil.getUsersForLookup();
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertNotEquals(null, result.users, 'Users list should not be null');
        System.assert(result.users.size() > 0,
                      'At least one active user should be returned');
    }
    
    @isTest
    static void testGetEmailSuggestions() {
        
        User u = [SELECT Id, Name, Username FROM User WHERE IsActive = true LIMIT 1];
        
        String searchKey = u.Name.substring(0, 2);
        
        Test.startTest();
        List<NoteUtil.EmailSuggestion> suggestions =
            NoteUtil.getEmailSuggestions(searchKey, null);
        Test.stopTest();
        
        System.assertNotEquals(null, suggestions, 'Suggestions should not be null');
        System.assert(suggestions.size() > 0,
                      'At least one email suggestion should be returned');
        System.assertNotEquals(null, suggestions[0].email,
                               'Email should be populated');
    }
    
}