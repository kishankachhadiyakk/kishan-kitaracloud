/**
 * @description : Integration logging utility to track API calls and exceptions
 * @author 		: Kitaracloud Techlabs
 * @date		: April 11, 2025
 */
public class NileIntegrationLog {
    
    /**
     * Logs an integration call (success or error).
     *
     * @param methodType HTTP method type (GET, POST, PUT, DELETE)
     * @param endpointUrl API endpoint URL
     * @param requestBody Request body sent to the API
     * @param responseBody Response body received from the API
     * @param statusCode HTTP status code
     * @param errorMessage Optional error message or exception details
     * @param isSuccess Boolean indicating success (true) or failure (false)
     * @param logType Type of log (API Error, Processing Error, Success)
     * @param userActionNeeded Whether user action is required (Yes/No)
     * @param system Integration system name (e.g., Gmail Integration, NetSuite Integration)
     */
     public static void logIntegration(
        String methodType,
        String endpointUrl,
        String requestBody,
        String responseBody,
        Integer statusCode,
        String errorMessage,
        Boolean isSuccess,
        String logType,
        String userActionNeeded,
        String systemName,
         String RelatedtoId	
    ) {
        try {
            Nile_Integration_Log__c logEntry = new Nile_Integration_Log__c();
            
            logEntry.Method_Type__c = methodType;
            logEntry.Endpoint_URL__c = endpointUrl;
            logEntry.Request_Body__c = requestBody;
            logEntry.Response_Body__c = responseBody;
            logEntry.Status_Code__c = statusCode;
            logEntry.Error_Message__c = errorMessage;
            logEntry.Timestamp__c = System.now();
            logEntry.User_Email__c = UserInfo.getUserEmail();
            logEntry.Success_Failure__c = isSuccess ? 'Success' : 'Failure';
            logEntry.Log_Type__c = logType;
            logEntry.User_Action_Needed__c = userActionNeeded;
            logEntry.System__c = systemName;
            logEntry.Related_To_Id__c = RelatedtoId;
            
            insert logEntry;
        } catch (Exception ex) {
            // Optional: Consider logging this to another fallback system or error handler
            System.debug('Failed to log integration event: ' + ex.getMessage());
        }
    }
}