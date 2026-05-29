/**@@
#APEX CLASS NAME  : ForecastSubmitCtrl
#DESCRIPTION      : This Apex class used to Send Forecast Email to Manager
@@**/

public class ForecastSubmitCtrl {
    /**@@
        #Method Name   : sendForecastEmail
        #DESCRIPTION   : This method is used to Send Forecast Email to Manager
        #Paramaters    : none
        #Return Type   : null
    @@**/
    @AuraEnabled
    public static String sendForecastEmail(String userNote) {
        try {
            Id loggedInUserId = UserInfo.getUserId();
            Date datsub = System.today();
            String safeNote = userNote.escapeHtml4();
            List<ForecastingSubmission> submissionList = [
                SELECT Id, ForecastOwnerId, Name, PeriodStartDate, SubmissionDateTime, Note, ForecastingTypeId,
                ForecastOwner.Name, ForecastOwner.UserRoleId, PeriodId	
                FROM ForecastingSubmission WHERE IsLatest = TRUE AND ForecastOwnerId = :loggedInUserId ORDER BY PeriodStartDate ASC
                
            ];
            
            String userName = UserInfo.getUserName();
            if(!submissionList.isEmpty()) {
                UserRole submitterRole = [SELECT Id, Name, ParentRoleId, ForecastUserId, ParentRole.Name, ParentRole.ForecastUserId FROM UserRole WHERE Id = :submissionList[0].ForecastOwner.UserRoleId LIMIT 1];
                if(submitterRole.ParentRoleId == null) {
                    return 'Your user has not been added to the forecast role hierarchy';
                }
                
                User manager;
                if(submitterRole.ParentRole.ForecastUserId != null) {
                    List<User> managers = [SELECT Id, Name, Email FROM User WHERE Id = :submitterRole.ParentRole.ForecastUserId AND IsActive = true LIMIT 1];
                    if (!managers.isEmpty()) {
                        manager = managers[0]; 
                    } else {
                        manager = [SELECT Id, Name, Email FROM User WHERE Email = : Label.To_Address_for_Inactive_User LIMIT 1];
                    }
                }
                if(submissionList[0].ForecastOwner.Name == 'Zoe Gum'){
                    manager = [Select Id, Name, Email From User Where Email = :Label.Forecast_Submission_Notification_to_Address]; 
                }
                if(manager != null) {
                    sendEmailtoManager(manager, submissionList, null, null, safeNote);return 'Success';
                }
                
            } 
        }
        catch(Exception e) {NileException.logException(e);return e.getMessage();
                           }//End of catch
        return 'Please Submit Forecast before send Notification to your Manager'; 
    }//End of Method
    
    /**@@
        #Method Name   : sendEmailtoManager
        #DESCRIPTION   : This method is used to Send Forecast Email to Manager
        #Paramaters    : User, List<ForecastingSubmission>, Map<String, Map<String, Decimal>>
        #Return Type   : null
    @@**/
    public static void sendEmailtoManager(User manager, List<ForecastingSubmission> submissions, Map<String, Map<String, Decimal>> mapSubmissionWithCategoriesParam, Map<Id, Period> periodsParam, String safeNote) {
        try{
        Map<Id, ForecastingSubmission> submissionMap = new Map<Id, ForecastingSubmission>();
        Set<Id> submissionIds = new Set<Id>();
        Set<Id> periodIds = new Set<Id>();
        Date datesubcl = System.today();
        String userName1  = UserInfo.getUserName();
        for(ForecastingSubmission submission : submissions) {
            submissionMap.put(submission.Id, submission);
            submissionIds.add(submission.Id);
            if(submission.PeriodId != null) {
                periodIds.add(submission.PeriodId);
            }
        }
        
        // Get all submission items for all submissions
        Map<Id, List<ForecastingSubmissionItem>> submissionItemsMap = new Map<Id, List<ForecastingSubmissionItem>>();
        for(ForecastingSubmissionItem item : [SELECT Id, Amount, ForecastingItemCategory, ForecastingSubmissionId, Name 
                                             FROM ForecastingSubmissionItem 
                                             WHERE ForecastingSubmissionId IN :submissionIds]) {
            if(!submissionItemsMap.containsKey(item.ForecastingSubmissionId)) {
                submissionItemsMap.put(item.ForecastingSubmissionId, new List<ForecastingSubmissionItem>());
            }
            submissionItemsMap.get(item.ForecastingSubmissionId).add(item);
        }
        
        // Get all periods
        Map<Id, Period> periodsMap = new Map<Id, Period>();
        if(!periodIds.isEmpty()) {
            periodsMap = new Map<Id, Period>([SELECT Id, EndDate, FiscalYearSettingsId, FullyQualifiedLabel, 
                                            IsForecastPeriod, Number, PeriodLabel, QuarterLabel, StartDate, Type 
                                            FROM Period 
                                            WHERE Id IN :periodIds]);
        }
        
        // Use provided parameters if available
        if(periodsParam != null) {
            periodsMap = periodsParam;
        }
        
        // Process submission items into category-amount maps
        Map<Id, Map<String, Decimal>> submissionCategoryAmountMap = new Map<Id, Map<String, Decimal>>();
        
        if(mapSubmissionWithCategoriesParam != null) {
            // Use provided parameter map if available
            for(String submissionId : mapSubmissionWithCategoriesParam.keySet()) {
                system.debug('submissionId=='+submissionId);
                system.debug('mapSubmissionWithCategoriesParam=='+mapSubmissionWithCategoriesParam);
                if(submissionId != null){
                    submissionCategoryAmountMap.put(Id.valueOf(submissionId), mapSubmissionWithCategoriesParam.get(submissionId));
                }
            }
        } else {
            // Process from database query results
            for(Id submissionId : submissionItemsMap.keySet()) {
                Map<String, Decimal> categoryAmountMap = new Map<String, Decimal>();
                for(ForecastingSubmissionItem item : submissionItemsMap.get(submissionId)) {
                    categoryAmountMap.put(item.ForecastingItemCategory, item.Amount);
                }
                submissionCategoryAmountMap.put(submissionId, categoryAmountMap);
            }
        }
        
            // Prepare email
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            String ccAddress = Label.Forecast_Submission_Notification_to_Address;
            
            mail.setToAddresses(new String[] { manager.Email });
            mail.setCcAddresses(new String[] { ccAddress }); 
            
            // Set subject based on number of submissions
            if(submissions.size() == 1) {
                mail.setSubject(submissions[0].ForecastOwner.Name + ' forecast submission');
            } else {
                mail.setSubject(submissions[0].ForecastOwner.Name + ' and others forecast submissions');
            }
            
            String baseUrl = URL.getOrgDomainUrl().toExternalForm();
            Id loggedInUserIdExt = UserInfo.getUserId();
            Date datsubext = System.today();
            Id loggedInUser1 = UserInfo.getUserId();
            Date datsub2 = System.today();
            // Create HTML body with proper formatting
            String htmlBody = '<html><body>';
            htmlBody += 'Hello ' + manager.Name + ',<br/><br/>';
            
            if(submissions.size() == 1) {
                ForecastingSubmission submission = submissions[0];
                String userProfileUrl = baseUrl + '/' + submission.ForecastOwnerId;
                htmlBody += '<a href="' + userProfileUrl + '">' + submission.ForecastOwner.Name + '</a>' + 
                    ' has submitted a forecast.<br/><br/>';
            } else {
                htmlBody += 'The following team members have submitted forecasts:<br/><br/>';
                
                String userProfileUrl = baseUrl + '/' + submissions[0].ForecastOwnerId;
                htmlBody += '- <a href="' + userProfileUrl + '">' + submissions[0].ForecastOwner.Name + '</a><br/>';
                
                htmlBody += '<br/>';
            }
            
            if(String.isNotBlank(safeNote)) {
                htmlBody += '<br/><b>Additional Notes:</b> ' + safeNote + '<br/>';
            }
            
            // Build table header
            htmlBody += '<table border="1" cellpadding="5" cellspacing="0" style="border-collapse: collapse;">';
            htmlBody += '<tr><th>Submission Details</th>';
            
            // Add column headers for each submission period
            for(ForecastingSubmission submission : submissions) {
                Period period = periodsMap.get(submission.PeriodId);
                if(period != null) {
                    htmlBody += '<th>' + period.FullyQualifiedLabel + '</th>';
                } else {
                    htmlBody += '<th>Unknown Period</th>';
                }
            }
            htmlBody += '</tr>';
            
            // Add row for submission date
            htmlBody += '<tr><td>Submit Date</td>';
            for(ForecastingSubmission submission : submissions) {
                htmlBody += '<td>';
                if(submission.SubmissionDateTime != null) {
                    htmlBody += submission.SubmissionDateTime.format('MM/dd/yyyy');
                }
                htmlBody += '</td>';
            }
            htmlBody += '</tr>';
            
            // Add row for quarter start date
            htmlBody += '<tr><td>Quarter Start Date</td>';
            for(ForecastingSubmission submission : submissions) {
                Period period = periodsMap.get(submission.PeriodId);
                htmlBody += '<td>';
                if(period != null && period.StartDate != null) {
                    htmlBody += period.StartDate.format();
                }
                htmlBody += '</td>';
            }
            htmlBody += '</tr>';
            
            // Add row for quarter end date
            htmlBody += '<tr><td>Quarter End Date</td>';
            for(ForecastingSubmission submission : submissions) {
                Period period = periodsMap.get(submission.PeriodId);
                htmlBody += '<td>';
                if(period != null && period.EndDate != null) {
                    htmlBody += period.EndDate.format();
                }
                htmlBody += '</td>';
            }
            htmlBody += '</tr>';
            
            // Add rows for each forecast category
            String[] categories = new String[]{'BestCaseOnly', 'ClosedOnly', 'CommitOnly', 'MostLikelyOnly', 'PipelineOnly'};
                String[] categoryLabels = new String[]{'Best Case', 'Won', 'Commit', 'Most Likely', 'Pipeline'};
                    
                    for(Integer i = 0; i < categories.size(); i++) {
                        htmlBody += '<tr><td>' + categoryLabels[i] + '</td>';
                        for(ForecastingSubmission submission : submissions) {
                            Map<String, Decimal> categoryAmountMap = submissionCategoryAmountMap.get(submission.Id);
                            htmlBody += '<td>';
                            if(categoryAmountMap != null && categoryAmountMap.containsKey(categories[i])) {
                                htmlBody += '$' + categoryAmountMap.get(categories[i]);
                            } else {
                                htmlBody += '$0';
                            }
                            htmlBody += '</td>';
                        }
                        htmlBody += '</tr>';
                    }
            
            htmlBody += '</table>';
            Id loggedInUserIdInt = UserInfo.getUserId();
            Date datsubint = System.today();
            // Add notes for each submission
            if(String.isNotBlank(submissions[0].Note)) {
                htmlBody += '<br/><b>Notes:</b> ' + submissions[0].Note + '<br/>';
            }
            
            htmlBody += '<br/>';
            
            
            // Add forecast links
            htmlBody += '<br/><b>View Forecasts:</b><br/>';
            String forecastUrl = baseUrl + '/lightning/page/forecasting?c__forecastingTypeId=' + 
                submissions[0].ForecastingTypeId + '&c__forecastingOwnerId=' + submissions[0].ForecastOwnerId;
            htmlBody += '<a href="' + forecastUrl + '">View Forecast</a><br/>';
            
            
            htmlBody += '<br/>Please review the submissions at your earliest convenience.';
            htmlBody += '</body></html>';
            
            mail.setHtmlBody(htmlBody);
            Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
            // Store the note in custom object
             Id loggedInUserId = UserInfo.getUserId();
                Forecast_Submission_Note__c noteRecord = new Forecast_Submission_Note__c(
                    Forecasting_Submission_Id__c = submissions[0].Id,
                    Note__c = safeNote,
                    Submitted_By__c = loggedInUserId,
                    Submission_Date__c = submissions[0].SubmissionDateTime
                );
                insert noteRecord;
        }catch(Exception e) {NileException.logException(e);
                            }
    }//End of Method
    
    /**@@
        #Method Name   : sendEmailtoManager (Legacy support)
        #DESCRIPTION   : This method is used to Send Forecast Email to Manager (single submission)
        #Paramaters    : User, ForecastingSubmission, Map<String, Decimal>
        #Return Type   : null
    @@**/
    public static void sendEmailtoManager(User manager, ForecastingSubmission submission, Map<String, Decimal> mapcategorywithAmountParam, Period periodParam, String safeNote) {
        // Call the new method with a list containing the single submission
       List<ForecastingSubmission> lstSub = new List<ForecastingSubmission>();
        lstSub.add(submission);
        sendEmailtoManager(manager, lstSub, 
                           mapcategorywithAmountParam != null ? new Map<String, Map<String, Decimal>>{submission.Id => mapcategorywithAmountParam} : null, 
                           periodParam != null ? new Map<Id, Period>{submission.PeriodId => periodParam} : null, safeNote);
    }//End of Method
}