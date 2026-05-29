/**@@
#APEX CLASS NAME  : FlowExceptionLog
#DESCRIPTION      : This Apex Class is used to create exception log with all details.
#Created By       : Kishan Kacchadiya.
@@**/
public class FlowExceptionLog {
    // Static queries moved to class level
    private static final String USER_QUERY = 
        'SELECT Id, Username, ProfileId, Profile.Name, UserRoleId, UserRole.Name, UserType, LocaleSidKey, TimeZoneSidKey ' +
        'FROM User WHERE Id = :userId';
    
    private static final String AUTH_SESSION_QUERY = 
        'SELECT Id, ParentId, SessionType, SessionSecurityLevel, SourceIp, LoginHistoryId, LoginType ' +
        'FROM AuthSession WHERE UsersId = :userId';
    
    private static final String PROFILE_QUERY = 
        'SELECT Id, UserLicenseId, UserLicense.Name, UserLicense.LicenseDefinitionKey ' +
        'FROM Profile WHERE Id = :profileId';
    
    private static final String LOGIN_HISTORY_QUERY = 
        'SELECT Id, SourceIp, Platform, Browser, Application, LoginTime ' +
        'FROM LoginHistory WHERE UserId = :userId ORDER BY LoginTime DESC LIMIT 1';

    @InvocableMethod
    public static void createExceptionLog(List<Request> requests) {
        Request req = requests[0];
        String userId = UserInfo.getUserId();
        String FlowAPIName = req.FlowAPIName;
        String LogEntryMessage = req.LogEntryMessage;
        String FlowFaultMessage = req.FlowFaultMessage;
        String RecordID = req.RecordID;
        
        // Execute queries using the static strings
        User currentUser = Database.query(USER_QUERY.replace(':userId', '\'' + userId + '\''));
        List<AuthSession> sessions = Database.query(AUTH_SESSION_QUERY.replace(':userId', '\'' + userId + '\''));
        Profile prof = Database.query(PROFILE_QUERY.replace(':profileId', '\'' + currentUser.ProfileId + '\''));
        List<LoginHistory> loginHistories = Database.query(LOGIN_HISTORY_QUERY.replace(':userId', '\'' + userId + '\''));

        // Create the exception log record
        Nilesecure_Exception_Logs__c objNEL = new Nilesecure_Exception_Logs__c();
        objNEL.TransactionId__c = System.UUID.randomUUID().toString();
        objNEL.RequestId__c = System.Request.getCurrent().getRequestId();
        objNEL.Start_Time__c = system.now();
        objNEL.FlowLabel__c = FlowAPIName;
        objNEL.ExceptionMessage__c = FlowFaultMessage;
        objNEL.Related_To_Id__c = RecordID;
        
        // User information
        objNEL.LoggedByUsername__c = currentUser.Username;
        objNEL.ProfileId__c = currentUser.ProfileId;
        objNEL.ProfileName__c = currentUser.Profile.Name;
        objNEL.UserRoleId__c = currentUser.UserRoleId;
        objNEL.UserRoleName__c = currentUser.UserRole.Name;
        objNEL.UserType__c = currentUser.UserType;
        objNEL.Locale__c = currentUser.LocaleSidKey;
        objNEL.TimeZoneName__c = currentUser.TimeZoneSidKey;
        
        // Profile and license information
        objNEL.UserLicenseId__c = prof.UserLicenseId;
        objNEL.UserLicenseName__c = prof.UserLicense.Name;
        objNEL.UserLicenseDefinitionKey__c = prof.UserLicense.LicenseDefinitionKey;
        
        // Session information
        if (!sessions.isEmpty()) {
            objNEL.ParentSessionId__c = sessions[0].ParentId;
            objNEL.SessionId__c = sessions[0].Id;
            objNEL.SessionType__c = sessions[0].SessionType;
            objNEL.SessionSecurityLevel__c = sessions[0].SessionSecurityLevel;
            objNEL.SourceIp__c = sessions[0].SourceIp;
            objNEL.LoginHistoryId__c = sessions[0].LoginHistoryId;
            objNEL.LoginType__c = sessions[0].LoginType;
        }
        
        // Login history information
        if (!loginHistories.isEmpty()) {
            objNEL.LoginApplication__c = loginHistories[0].Application;
            objNEL.LoginPlatform__c = loginHistories[0].Platform;
            objNEL.LoginBrowser__c = loginHistories[0].Browser;
        }
        
        insert objNEL;
    }

    public class Request {
        @InvocableVariable(required = true)
        public String FlowAPIName;
        
        @InvocableVariable(required = true)
        public String LogEntryMessage;
        
        @InvocableVariable(required = false)
        public String FlowFaultMessage;
        
        @InvocableVariable(required = false)
        public String RecordID;
    }
}