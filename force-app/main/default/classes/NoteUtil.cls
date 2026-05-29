public with sharing class NoteUtil {
    
    @AuraEnabled
    public static List<Note__c> getNotes(Id parentId, String searchKey) {
        
        Set<String> allowedProfiles = new Set<String>();
        for (Note_Email_Profile__mdt cmd :
             [SELECT Profile_Name__c 
              FROM Note_Email_Profile__mdt]) {
                  
                  allowedProfiles.add(cmd.Profile_Name__c);
              }
        
        if (allowedProfiles.isEmpty()) {
            return new List<Note__c>();
        }
        
        Schema.SObjectType parentType = parentId.getSObjectType();
        
        String baseQuery =
            'SELECT Id, Name, Description__c, CreatedDate, CreatedBy.Name ' +
            'FROM Note__c ' +
            'WHERE CreatedBy.Profile.Name IN :allowedProfiles ' +
            'AND Name LIKE :searchPattern ';
        
        String searchPattern = '%' + searchKey + '%';
        
        if (parentType == Opportunity.SObjectType) {
            return Database.query(
                baseQuery + ' AND Opportunity__c = :parentId ORDER BY CreatedDate DESC'
            );
        } else if (parentType == Lead.SObjectType) {
            return Database.query(
                baseQuery + ' AND Lead__c = :parentId ORDER BY CreatedDate DESC'
            );
        } else if (parentType == Contact.SObjectType) {
            return Database.query(
                baseQuery + ' AND Contact__c = :parentId ORDER BY CreatedDate DESC'
            );
        }
        
        return new List<Note__c>();
    }
    
    @AuraEnabled
    public static List<EmailSuggestion> getEmailSuggestions(String searchKey, Id recordId) {
        List<EmailSuggestion> suggestions = new List<EmailSuggestion>();
        Set<String> addedEmails = new Set<String>();
        String searchPattern = '%' + searchKey + '%';
        
        try {
            List<User> users = [
                SELECT Id, Name, Username 
                FROM User 
                WHERE IsActive  = true 
                AND Username != null
                AND (Name LIKE :searchPattern OR Username LIKE :searchPattern)
                ORDER BY Name 
                LIMIT 50
            ];
            
            for (User u : users) {
                if (String.isNotBlank(u.Username) && u.Username.contains('@')) {
                    if (!addedEmails.contains(u.Username.toLowerCase())) {
                        suggestions.add(new EmailSuggestion(u.Id, u.Name, u.Username));
                        addedEmails.add(u.Username.toLowerCase());
                    }
                }
            }
            
        } catch (Exception e) {
            System.debug('Error in getEmailSuggestions: ' + e.getMessage());
            System.debug('Stack trace: ' + e.getStackTraceString());
            NileException.logException(e);
        }
        
        return suggestions;
    }
    
    private static String buildQnA(
        SObject record,
        String fieldApiName,
        Integer index
    ) {
        Schema.DescribeFieldResult dfr =
            record.getSObjectType()
            .getDescribe()
            .fields.getMap()
            .get(fieldApiName)
            .getDescribe();
        
        String question = dfr.getInlineHelpText();
        Object valueObj = record.get(fieldApiName);
        
        //String answer = valueObj == null ? '—' : String.valueOf(valueObj);
        
        if (String.isBlank(question)) {
            question = dfr.getLabel(); // fallback
        }
        
        return '<b>' + index + ') ' + question + '</b><br/>' +
            '  - ' + String.valueOf(valueObj) +
            '<br/><br/>';
    }
    
    @AuraEnabled
    public static void sendEmail(
        List<Id> noteIds,
        List<Id> toAddresses,
        List<String> extraEmails
    ) {
        try {
            if (noteIds == null || noteIds.isEmpty()) {
                throw new AuraHandledException('No note selected.');
            }
            
            // Fetch note
            Note__c noteRecord = [
                SELECT Name, Description__c,
                Are_they_considering_other_solutions__c,
                Engagement_with_Buying_Committee__c,
                Incumbent_Network_Management__c,
                Is_there_a_compelling_event_to_purchase__c,
                Key_Next_Steps_from_Meeting__c,
                What_are_their_main_pain_points__c,
                Scope_of_opportunity__c,
                Lead_Source__c
                FROM Note__c
                WHERE Id = :noteIds[0]
                LIMIT 1
            ];
            
            Set<String> validEmails = new Set<String>();
            
            if (toAddresses != null && !toAddresses.isEmpty()) {
                for (User u : [
                    SELECT Email
                    FROM User
                    WHERE Id IN :toAddresses
                    AND Email != null AND IsActive = true
                ]) {
                    validEmails.add(u.Email.toLowerCase());
                }
            }
            
            if (extraEmails != null) {
                for (String email : extraEmails) {
                    if (!String.isBlank(email)) {
                        validEmails.add(email.trim().toLowerCase());
                    }
                }
            }
            
            if (validEmails.isEmpty()) {
                throw new AuraHandledException('No valid email addresses provided.');
            }
            
            // Build email body
            String body = '';
            Integer qNo = 1;
            body += noteRecord.Description__c;
            
            Schema.DescribeFieldResult dfr =
            noteRecord.getSObjectType()
            .getDescribe()
            .fields.getMap()
            .get('Lead_Source__c')
            .getDescribe();
        
            String question = dfr.getInlineHelpText();
            Object valueObj = noteRecord.get('Lead_Source__c');
            body += '<b>' + question + '</b>: ' + valueObj + '<br/><br/>';
            String recURL = URL.getOrgDomainURL().toExternalForm() + '/' +noteRecord.Id;
            body += '<b>Link to Record:  </b>'+ '<a href="' + recURL + '">' + noteRecord.Name + '</a><br/><br/>';
            
            body += buildQnA(noteRecord, 'Key_Next_Steps_from_Meeting__c', qNo++);
            body += buildQnA(noteRecord, 'Is_there_a_compelling_event_to_purchase__c', qNo++);
            body += buildQnA(noteRecord, 'Incumbent_Network_Management__c', qNo++);
            body += buildQnA(noteRecord, 'What_are_their_main_pain_points__c', qNo++);
            body += buildQnA(noteRecord, 'Are_they_considering_other_solutions__c', qNo++);
            body += buildQnA(noteRecord, 'Engagement_with_Buying_Committee__c', qNo++);
            body += buildQnA(noteRecord, 'Scope_of_opportunity__c', qNo++); //for scope of opp
            //body += buildQnA(noteRecord, 'Lead_Source__c', qNo++); //for lead source
            
            // Send email
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setToAddresses(new List<String>(validEmails));
            mail.setSubject(noteRecord.Name);
            mail.setHtmlBody(body);
            mail.setSenderDisplayName(UserInfo.getName());
            
            if (!Test.isRunningTest()) {
                Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
            }
            
        } catch (Exception e) {
            NileException.logException(e);
            throw new AuraHandledException(e.getMessage());
        }
    }
    
    @AuraEnabled
    public static UsersWithMeta getUsersForLookup() {
        UsersWithMeta result = new UsersWithMeta();
        result.users = new List<UserWrapper>();
        result.defaultUsers = new List<UserWrapper>();
        
        try {
            String currentProfileName =
                [SELECT Name FROM Profile WHERE Id = :UserInfo.getProfileId()].Name;
            
            List<Note_Email_Profile__mdt> mdts = [
                SELECT Profile_Name__c, ToAddress__c
                FROM Note_Email_Profile__mdt
            ];
            
            Set<String> allowedProfileNames = new Set<String>();
            for (Note_Email_Profile__mdt mdt : mdts) {
                if (!String.isBlank(mdt.ToAddress__c)) {
                    allowedProfileNames.add(mdt.ToAddress__c);
                }
            }
            
            List<User> activeUsers;
            
            if (!allowedProfileNames.isEmpty()) {
                activeUsers = [
                    SELECT Id, Name, Email
                    FROM User
                    WHERE IsActive = true
                    AND Profile.Name IN :allowedProfileNames
                    ORDER BY Name
                ];
            } else {
                activeUsers = [
                    SELECT Id, Name, Email
                    FROM User
                    WHERE IsActive = true
                    ORDER BY Name
                ];
            }
            
            for (User u : activeUsers) {
                UserWrapper uw = new UserWrapper();
                uw.Id = u.Id;
                uw.Name = u.Name;
                uw.Email = u.Email;
                result.users.add(uw);
            }
            
            // Query default users directly by email from custom label
            String defaultEmailsLabel = System.Label.Send_Notes_Email;
            
            if (!String.isBlank(defaultEmailsLabel)) {
                Set<String> defaultEmailsSet = new Set<String>();
                for (String email : defaultEmailsLabel.split(',')) {
                    if (!String.isBlank(email)) {
                        defaultEmailsSet.add(email.trim().toLowerCase());
                    }
                }
                
                // Query users with matching emails
                List<User> defaultUsersList = [
                    SELECT Id, Name, Email
                    FROM User
                    WHERE Email IN :defaultEmailsSet
                    AND IsActive = true
                ];
                
                Set<String> foundEmails = new Set<String>();
                
                // Users found in org
                for (User u : defaultUsersList) {
                    UserWrapper uw = new UserWrapper();
                    uw.Id = u.Id;
                    uw.Name = u.Name;
                    uw.Email = u.Email;
                    uw.isUser = true;
                    result.defaultUsers.add(uw);
                    
                    foundEmails.add(u.Email.toLowerCase());
                }
                
                // Emails NOT found as Users → add as email-only
                for (String email : defaultEmailsSet) {
                    if (!foundEmails.contains(email)) {
                        UserWrapper uw = new UserWrapper();
                        uw.Id = null;          // Important
                        uw.Name = email;       // fallback display
                        uw.Email = email;
                        uw.isUser = false;
                        result.defaultUsers.add(uw);
                    }
                }
            }
            
            System.debug('Total users returned: ' + result.users.size());
            System.debug('Total default users: ' + result.defaultUsers.size());
            
        } catch (Exception e) {
            System.debug('⚠️ Exception in getUsersForLookup: ' + e.getMessage());
            System.debug('Stack trace: ' + e.getStackTraceString());
            NileException.logException(e);
        }
        
        return result;
    }
    
    public class EmailSuggestion {
        @AuraEnabled public String id { get; set; }
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public String email { get; set; }
        
        public EmailSuggestion(String id, String name, String email) {
            this.id = id;
            this.name = name;
            this.email = email;
        }
    }
    
    public class UserWrapper {
        @AuraEnabled public Id Id;
        @AuraEnabled public String Name;
        @AuraEnabled public String Email;
        @AuraEnabled public Boolean isUser;
    }
    
    public class UsersWithMeta {
        @AuraEnabled public List<UserWrapper> users;
        @AuraEnabled public List<UserWrapper> defaultUsers;
    }
}