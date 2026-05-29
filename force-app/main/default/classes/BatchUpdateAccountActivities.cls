/**
 * @@
 * #APEX CLASS NAME       : BatchUpdateAccountActivities
 * #DESCRIPTION           : Batch Apex class to analyze Account-related activities (Events, Tasks, and Emails) within a defined 6QA date range and update first and
 *                          last activity dates for AE and ISR users.Supports large data volumes using Database.Batchable and Database.Stateful.
 * #Created By            :
 * #Created Date          :
 * @@
 */
global class BatchUpdateAccountActivities implements Database.Batchable<sObject>, Database.Stateful {
    
    private Set<Id> processedAccountIds = new Set<Id>();
    
    // Constructor
    global BatchUpdateAccountActivities() {
        
    }
    
    // Start method
    global Database.QueryLocator start(Database.BatchableContext BC) {
        return Database.getQueryLocator([
            SELECT Id, account6QA6sense__c, account6QAStartDate6sense__c, account6QAEndDate6sense__c,
            X6QA_First_Activity_by_AE__c, X6QA_Last_Activity_by_AE__c,
            X6QA_First_Activity_by_ISR__c, X6QA_Last_Activity_by_ISR__c
            FROM Account
            WHERE account6QA6sense__c = true
            AND account6QAStartDate6sense__c != null
            AND account6QAEndDate6sense__c != null
        ]);
    }
    
    // Execute method 
    global void execute(Database.BatchableContext BC, List<Account> scope) {
        Map<Id, ActivityRecord> aeFirstActivities = new Map<Id, ActivityRecord>();
        Map<Id, ActivityRecord> aeLastActivities = new Map<Id, ActivityRecord>();
        Map<Id, ActivityRecord> isrFirstActivities = new Map<Id, ActivityRecord>();
        Map<Id, ActivityRecord> isrLastActivities = new Map<Id, ActivityRecord>();
        
        Set<Id> accountIds = new Set<Id>();
        for (Account acc : scope) {
            accountIds.add(acc.Id);
            processedAccountIds.add(acc.Id);
        }
        
        Map<Id, Account> accountMap = new Map<Id, Account>(scope);
        
        List<ActivityRecord> allActivities = new List<ActivityRecord>();
        try {
            for (Event evt : [SELECT Id, AccountId, WhatId, CreatedDate, CreatedBy.Email, CreatedBy.Profile.Name
                              FROM Event
                              WHERE (AccountId IN :accountIds OR WhatId IN :accountIds)]) {
                                  Id accountId = evt.AccountId != null ? evt.AccountId : evt.WhatId;
                                  if (accountId != null && accountMap.containsKey(accountId)) {
                                      allActivities.add(new ActivityRecord(
                                          accountId, 
                                          evt.CreatedDate, 
                                          evt.CreatedBy.Email, 
                                          evt.CreatedBy.Profile.Name
                                      ));
                                  }
                              }
            
            for (Task tsk : [SELECT Id, AccountId, WhatId, CreatedDate, CreatedBy.Email, CreatedBy.Profile.Name
                             FROM Task
                             WHERE (AccountId IN :accountIds OR WhatId IN :accountIds)]) {
                                 Id accountId = tsk.AccountId != null ? tsk.AccountId : tsk.WhatId;
                                 if (accountId != null && accountMap.containsKey(accountId)) {
                                     allActivities.add(new ActivityRecord(
                                         accountId, 
                                         tsk.CreatedDate, 
                                         tsk.CreatedBy.Email, 
                                         tsk.CreatedBy.Profile.Name
                                     ));
                                 }
                             }
            
            for (EmailMessage email : [SELECT Id, RelatedToId, CreatedDate, CreatedBy.Email, CreatedBy.Profile.Name
                                       FROM EmailMessage
                                       WHERE RelatedToId IN :accountIds]) {
                                           Id accountId = email.RelatedToId;
                                           if (accountId != null && accountMap.containsKey(accountId)) {
                                               allActivities.add(new ActivityRecord(
                                                   accountId, 
                                                   email.CreatedDate, 
                                                   email.CreatedBy.Email, 
                                                   email.CreatedBy.Profile.Name
                                               ));
                                           }
                                       }
        } catch (Exception e) {
            // Log the exception using the provided method and return false
            NileException.logException(e);
            return; // Exit the execute method, skipping further processing of this batch
        }
        
        for (ActivityRecord activity : allActivities) {
            Id accountId = activity.accountId;
            Account acc = accountMap.get(accountId);
            
            if (activity.createdDate.date() < acc.account6QAStartDate6sense__c || 
                activity.createdDate.date() > acc.account6QAEndDate6sense__c) {
                    continue;
                }
            
            if (activity.profileName != 'ADR' && activity.creatorEmail != 'dhrumit@nilesecure.com') {
                if (!aeFirstActivities.containsKey(accountId) || 
                    activity.createdDate < aeFirstActivities.get(accountId).createdDate) {
                        aeFirstActivities.put(accountId, activity);
                    }
                
                if (!aeLastActivities.containsKey(accountId) || 
                    activity.createdDate > aeLastActivities.get(accountId).createdDate) {
                        aeLastActivities.put(accountId, activity);
                    }
            } else if (activity.profileName == 'ADR') {
                if (!isrFirstActivities.containsKey(accountId) || 
                    activity.createdDate < isrFirstActivities.get(accountId).createdDate) {
                        isrFirstActivities.put(accountId, activity);
                    }
                
                if (!isrLastActivities.containsKey(accountId) || 
                    activity.createdDate > isrLastActivities.get(accountId).createdDate) {
                        isrLastActivities.put(accountId, activity);
                    }
            }
        }
        
        List<Account> accountsToUpdate = new List<Account>();
        
        for (Account acc : scope) {
            Boolean updated = false;
            
            if (aeFirstActivities.containsKey(acc.Id) && acc.X6QA_First_Activity_by_AE__c == null) {
                acc.X6QA_First_Activity_by_AE__c = aeFirstActivities.get(acc.Id).createdDate.date();
                updated = true;
            }
            
            if (aeLastActivities.containsKey(acc.Id)) {
                acc.X6QA_Last_Activity_by_AE__c = aeLastActivities.get(acc.Id).createdDate.date();
                updated = true;
            }
            
            if (isrFirstActivities.containsKey(acc.Id) && acc.X6QA_First_Activity_by_ISR__c == null) {
                acc.X6QA_First_Activity_by_ISR__c = isrFirstActivities.get(acc.Id).createdDate.date();
                updated = true;
            }
            
            if (isrLastActivities.containsKey(acc.Id)) {
                acc.X6QA_Last_Activity_by_ISR__c = isrLastActivities.get(acc.Id).createdDate.date();
                updated = true;
            }
            
            if (updated) {
                accountsToUpdate.add(acc);
            }
        }
        
        if (!accountsToUpdate.isEmpty()) {
            update accountsToUpdate;
        }
    }
    
    public class ActivityRecord {
        public Id accountId;
        public DateTime createdDate;
        public String creatorEmail;
        public String profileName;
        
        public ActivityRecord(Id accountId, DateTime createdDate, String creatorEmail, String profileName) {
            this.accountId = accountId;
            this.createdDate = createdDate;
            this.creatorEmail = creatorEmail;
            this.profileName = profileName;
        }
    }
    
    // Finish method
    global void finish(Database.BatchableContext BC) {
        System.debug('Batch job completed.' + processedAccountIds.size() + ' accounts.');
    }
    
}