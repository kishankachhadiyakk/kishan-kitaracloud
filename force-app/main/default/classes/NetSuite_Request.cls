public with sharing class NetSuite_Request {
    private String tempEndpoint;
    private String finalEndpoint;
    private HttpRequest request = new HttpRequest();
    private Boolean isSandbox;
    private Credencial_NS__mdt credentials;
    private Map<String, Object> queryParams = new Map<String, Object>();

    public NetSuite_Request() {
        this.isSandbox = [SELECT IsSandbox FROM Organization LIMIT 1].IsSandbox;
        this.credentials = Credencial_NS__mdt.getInstance(isSandbox ? 'DEV' : 'PROD');
    }

    public NetSuite_Request setEndpoint(String endpoint){
        this.tempEndpoint = endpoint;
        return this;
    }

    public NetSuite_Request setEndpoint(Endpoint_NS__mdt endpoint){
        this.parseQueryParameters(endpoint);
        return setEndpoint(isSandbox ? endpoint.URL_Dev__c : endpoint.URL_Prod__c);
    }
	
    public String getEndpoint() {
        return this.finalEndpoint;
    }
    
    public NetSuite_Request setQueryParam(String key, Object value){
        this.queryParams.put(key, value);
        return this;
    }

    public NetSuite_Request setQueryParam(Map<String, Object> queryParams){
        this.queryParams.putAll(queryParams);
        return this;
    }

    public NetSuite_Request setBody(String body) {
        this.request.setBody(body);
        return this;
    }

    public NetSuite_Request setTimeout(Integer timeout) {
        this.request.setTimeout(timeout);
        return this;
    }

    public NetSuite_Request setHeader(String key, String value){
        this.request.setHeader(key, value);
        return this;
    }

    public NetSuite_Request setMethod(String method) {
        this.request.setMethod(method);
        return this;
    }

    private void parseQueryParameters(Endpoint_NS__mdt endpoint){
        try {
            String queryParamsToParse = (isSandbox ? endpoint.URL_DEV_Parameters__c : endpoint.URL_PROD_Parameters__c);
            Map<String, Object> queryParamsMDT = (Map<String, Object>) JSON.deserializeUntyped(queryParamsToParse);
            setQueryParam(queryParamsMDT);
        } catch (Exception ex) {
            return;
        }
    }

    public void signRequest(){
        String nonce = String.valueOf(Crypto.getRandomLong());
        String timestamp = String.valueOf(DateTime.now().getTime() / 1000);
        Map<String,String> parameters = new Map<String,String>();
        parameters.put('oauth_consumer_key', credentials.Consumer_Key__c);
        if(!String.isBlank(credentials.Access_Token__c)){
            parameters.put('oauth_token', credentials.Access_Token__c);
        }
        parameters.put('oauth_signature_method','HMAC-SHA256');
        parameters.put('oauth_timestamp', timestamp);
        parameters.put('oauth_nonce', nonce);
        parameters.put('oauth_version', '1.0');

        String signature = generateSignature(credentials.Consumer_Secret__c + '&' + credentials.Token_Secret__c, parameters);
        system.debug(signature+'===signature====');
        String header = generateHeader(signature, parameters);
        system.debug(header+'===header====');

        request.setHeader('Authorization', header);    
        request.setHeader('Content-Type', 'application/json');
        request.setHeader('Prefer','transient');
    }
	
    public HttpResponse send(){
        String endpoint = this.tempEndpoint;
        Integer index = 0;
        for(String key : this.queryParams.keySet()){
            String encodedKey = EncodingUtil.urlEncode(key, 'UTF-8');
            String encodedValue = EncodingUtil.urlEncode(String.valueOf(this.queryParams.get(key)), 'UTF-8');
            endpoint += ((index < 1) ? '?' : '&') + encodedKey + '=' + encodedValue;
            index++;
        }
        System.debug('Sending to endpoint: ' + endpoint);
        this.finalEndpoint = endpoint;
        this.request.setEndpoint(endpoint);
        this.signRequest();
        return new Http().send(this.request);
    }

    private String generateHeader(String signature, Map<String, String> parameters) {
        parameters.put('realm', credentials.Realm__c);
        String header = 'OAuth ';
        for (String key : parameters.keySet()) {
            header += key + '="' + parameters.get(key) + '",';
        }
        return header + 'oauth_signature="' + signature + '"';
    }

    public static Map<String, Object> processResponse(String response){
        try {
            return (Map<String, Object>) JSON.deserializeUntyped(response);
        } catch (Exception ex) {
            return new Map<String, Object>();
        }
    }

    private String generateSignature(String consumerSecret, Map<String,String> parameters) {
        String s = createBaseString(parameters);
        Blob sig = Crypto.generateMac(
            'HmacSHA256',
            Blob.valueOf(s),
            Blob.valueOf(consumerSecret)
        );
        return EncodingUtil.urlEncode(EncodingUtil.base64encode(sig), 'UTF-8');
    }

    private String createBaseString(Map<String, String> oauthParams) {
        Map<String, String> params = oauthParams.clone();
        if(request.getMethod().equalsIgnoreCase('post') && request.getBody() != null && request.getHeader('Content-Type') == 'application/x-www-form-urlencoded') {
            params.putAll(getUrlParams(request.getBody()));
        }

        String host = request.getEndpoint();
        Integer n = host.indexOf('?');
        if(n > -1) {
            params.putAll(getUrlParams(host.substring(n + 1)));
            host = host.substring(0, n);
        }

        List<String> keys = new List<String>(params.keySet());
        keys.sort();
        String s = keys.get(0) + '=' + params.get(keys.get(0));
        for(Integer i = 1; i < keys.size(); i++) {
            s += '&' + keys.get(i) + '=' + params.get(keys.get(i));
        }

        return request.getMethod().toUpperCase() + '&' + EncodingUtil.urlEncode(host, 'UTF-8') + '&' + EncodingUtil.urlEncode(s, 'UTF-8');
    }

    private Map<String,String> getUrlParams(String value) {  
        Map<String, String> res = new Map<String, String>();
        if(String.isBlank(value)) return res;
        for(String s : value.split('&')) {
            List<String> kv = s.split('=');
            if(kv.size() > 1) {
                String encName = EncodingUtil.urlEncode(EncodingUtil.urlDecode(kv[0], 'UTF-8'), 'UTF-8').replace('+','%20');
                String encValue = EncodingUtil.urlEncode(EncodingUtil.urlDecode(kv[1], 'UTF-8'), 'UTF-8').replace('+','%20');
                res.put(encName, encValue);
            }
        }
        return res;
    }
}