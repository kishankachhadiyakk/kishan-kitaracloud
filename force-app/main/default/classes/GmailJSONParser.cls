public class GmailJSONParser {
    
    public static List<Map<String, Object>> parseMessageList(Map<String, Object> responseData) {
    List<Map<String, Object>> formattedMessages = new List<Map<String, Object>>();
        
         System.debug('Response Data: ' + responseData);
    
    Object messagesObj = responseData.get('messages');
    
    if (messagesObj != null && messagesObj instanceof List<Object>) {
        List<Object> messages = (List<Object>)messagesObj;
        
        for (Object msgObj : messages) {
            if (msgObj instanceof Map<String, Object>) {
                Map<String, Object> msgMap = (Map<String, Object>)msgObj;
                formattedMessages.add(msgMap);
            } 
        }
    }
    
    return formattedMessages;
}
    
    public static Map<String, String> parseEmailDetails(Map<String, Object> emailDetails) {
        Map<String, String> parsedDetails = new Map<String, String>();
        
        System.debug('Email Details: ' + emailDetails);
        
        parsedDetails.put('messageId', (String) emailDetails.get('id'));
        
        parsedDetails.put('threadId', (String) emailDetails.get('threadId'));
        
        parsedDetails.put('subject', (String) emailDetails.get('snippet'));
        
        Map<String, Object> payload = (Map<String, Object>)emailDetails.get('payload');
        if (payload != null) {
            List<Object> headers = (List<Object>)payload.get('headers');
            if (headers != null) {
                for (Object headerObj : headers) {
                    Map<String, Object> header = (Map<String, Object>) headerObj;
                    String name = (String) header.get('name');
                    String value = (String) header.get('value');
                    
                    if (name == 'Subject') {
                        value = value.replaceFirst('^Sandbox:\\s*', '');
                        parsedDetails.put('subject', value);
                    } else if (name == 'From') {
                        parsedDetails.put('from', value);
                        String fromEmail = extractEmailAddress(value);
                        parsedDetails.put('fromEmail', fromEmail);
                    } else if (name == 'To') {
                        parsedDetails.put('to', value);
                        // Extract email address from "Name <email@example.com>" or multiple addresses
                        String toEmail = extractEmailAddress(value);
                        parsedDetails.put('toEmail', toEmail);
                    } else if (name == 'Date') {
                        parsedDetails.put('date', value);
                    }
                }
            }
            
            // Extract body content
            String bodyData = extractBodyContent(payload);
            parsedDetails.put('body', bodyData);
        }
        
        return parsedDetails;
    }
    
    // Helper method to extract email addresses from format "Name <email@example.com>"
    private static String extractEmailAddress(String fullEmailString) {
        if (fullEmailString == null) return '';
        
        // Check for the standard format: "Name <email@example.com>"
        Pattern emailPattern = Pattern.compile('<([^>]+)>');
        Matcher matcher = emailPattern.matcher(fullEmailString);
        
        if (matcher.find()) {
            return matcher.group(1);
        } else if (fullEmailString.contains('@')) {
            // If no angle brackets but contains @, assume it's a plain email address
            return fullEmailString.trim();
        }
        
        return '';
    }
    
    // Helper method to extract body content from payload
    private static String extractBodyContent(Map<String, Object> payload) {
        Map<String, Object> body = (Map<String, Object>) payload.get('body');
        if (body != null && body.get('data') != null) {
            String encodedData = (String) body.get('data');
            return decodeBase64Content(encodedData);
        }
        
        // Check for multipart content
        List<Object> parts = (List<Object>) payload.get('parts');
        if (parts != null) {
            for (Object partObj : parts) {
                Map<String, Object> part = (Map<String, Object>) partObj;
                String mimeType = (String) part.get('mimeType');
                
                // Handle both text/plain and text/html parts
                if (mimeType == 'text/plain' || mimeType == 'text/html') {
                    Map<String, Object> partBody = (Map<String, Object>) part.get('body');
                    if (partBody != null && partBody.get('data') != null) {
                        String encodedData = (String) partBody.get('data');
                        return decodeBase64Content(encodedData); // Decode base64 content
                    }
                }
                
                if (part.containsKey('parts')) {
                    String bodyContent = extractBodyContent(part); // Handle nested parts
                    if (!String.isEmpty(bodyContent)) {
                        return bodyContent;
                    }
                }
            }
        }
        
        // Return empty if no body found
        return '';
    }
    
    // Helper method to decode base64 content
    private static String decodeBase64Content(String encodedData) {
        if (encodedData != null) {
            // URL-safe Base64 has '-' and '_' instead of '+' and '/'
            encodedData = encodedData.replace('-', '+').replace('_', '/');
            
            Blob decodedBlob = EncodingUtil.base64Decode(encodedData);
            return decodedBlob.toString();
        }
        return '';
    }
}