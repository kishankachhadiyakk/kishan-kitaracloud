public class GoogleServiceAccountAuth {
    private static Gmail_Integration_Credential__mdt getCredentials() {
        return Gmail_Integration_Credential__mdt.getInstance('KitaracloudDomain');
    }
    
    public static String getAccessToken(String userEmail) {
        Gmail_Integration_Credential__mdt credentials = getCredentials();
        String SERVICE_ACCOUNT_EMAIL = credentials.Service_Account_Email__c;
        system.debug('PRIVATE_KEY@@' + credentials.Private_Key__c);
        String PRIVATE_KEY = '-----BEGIN PRIVATE KEY-----\nMIIEvAIBADANBgkqhkiG9w0BAQEFAASCBKYwggSiAgEAAoIBAQDJmlcY4+3f+fXc\njtMhUyZ2Fdk6y7KCvWte2eVydtr4OCIi10ULnkghD7hbzJaY5VAyryWfv+fXPXN+\nIAxOp5gt3sAeM9mqsxgV3kVM6eroqENl6QFWbgrWqK8+GZrJbidVetUPZbnQdNCY\nuexOebS4mJ/op8bHemP7jjw2JVTruPc3yLNhs2UrejHMibF79mSWiKoAsHhUkrgC\nyJJjL5MR5GTpRRzQcTYHgIKWqPkV27KWWV0QuAaBXM5+F84EhIFaVgF/2L9lPVW2\n1wLZCefcPgFoceXl2Fyq1tQ9ubS4IHedF7mopXOAA4CpvZ8rJ8oWNjEFaMSb5GtY\niTddrFQBAgMBAAECggEABetxpQYVVysvblplxe/bfGJsGmM+ksL13wdCKuQlTh5U\n10XPrdWIG+tqoAxv/B2YpyJYNhqEF+CCroiJn/ohGHC23rQqTy461fKMwaNJPetp\n7jlDLCrnR9IUcjv9fO5uen60uKLlq8KwWNm1wACoHzcBFAtwJW2ZN7rflv3t4k2C\n3GZlbasrw7ohAECuyt+fLxqRhqkdwbolioMh6iEw52ok4Dsil1O2WaGPetl+s3+O\n+1r3lDFHw5NeP5kR327sH3MEN0tSdI1kmObBasqLqGZCsLIc5WtsO5RBCbzN87Mp\nx8aWtP+rMryMMHcx0BiNyqy+8tVCipoFSIyfI+7LaQKBgQDxC8323Fu76LZxaEWS\n53GA8aHa7Ba9d5YRc3V73w+xyEMBvcQL3NrsuXXzy3Ym4nmC5AXz6+a3f/h9b6Dg\n5b2qRMnmc9nrDZUCzTuB3klZTi3fzrNYgHNpsTWTxONgmwLnaLrmP7sQwNCl1Ufz\nzxgNprojpFJtJhnvFh6h60IMmQKBgQDWHB1Y2yI5pTifGZhWlBCc+Z/4PU4yR1c9\n5NLBvbIorXJSkwzSTKCF0jf5DAVVqzFM5DxOM1pvbx/L1M2y+A8VsSQN1eWezD7T\n4SE06cu4t1i0NKalAS4e0y+YX3ML0+79HVDfPOYrSS9OXWm+JQ34xHxikxh0HQBt\nhFywrXj7qQKBgGUYDFPCa37NxOafUr6f7syjirxkU802wGulPtqq3Mw1L1Uln3lS\nMUcjKUMMTAtW5JtuwshgYa0IMNF65cAs2nT00LCkWfrpAVvhc1muPpkD3t2EtVci\n2ES1m8DTzIERwhAHrosuo2gNVfSXFMw+SNpA2MRmAGPinPHXFxXVsyfRAoGAZAn8\n2FCC/EYrX4MY/5Ls9DtaOCWEzM8yfxPUOXvFq2XnHZfhjL0K35vqVS39rBpxzYhy\neONbpOdaBuXmOnHWsn7y5pgDUqAB1wPAfTWj3ymjg4d6OWyEvRhVi69FVMhwSMmS\nyMtui9kFBmt1BcfQcGR17aTm7xHB6mnG2TIkbgkCgYAnpxBB9GwNJgRkDL2uva6N\nIfm8XQtwDug64489RaVwtwdaOOctdKt4zZTP4U9lIdzpfhXU3HFW1NeMRnbDmowQ\nSC0ltZqDuNGgOOfPbxYnsKNujuBgQHyIjDACjsz/nM3EFu4qBtxZgaGrL/Ck+8mJ\nVFAmJnaCvzT6JanKZEC2ow==\n-----END PRIVATE KEY-----\n'; 
        String SCOPE = credentials.Scope__c;
        
        // Create JWT claims
        Long currentTime = System.currentTimeMillis() / 1000;
        Map<String, Object> claims = new Map<String, Object>{
            'iss' => SERVICE_ACCOUNT_EMAIL,
            'scope' => SCOPE,
            'aud' => 'https://oauth2.googleapis.com/token',
            'exp' => currentTime + 3600,
            'iat' => currentTime,
            'sub' => userEmail
        };
        
        // Create JWT header and payload
        String header = '{"alg":"RS256","typ":"JWT"}';
        String encodedHeader = base64UrlEncode(Blob.valueOf(header));
        
        String payload = JSON.serialize(claims);
        String encodedPayload = base64UrlEncode(Blob.valueOf(payload));
        
        // Create signature using RSA-SHA256
        String input = encodedHeader + '.' + encodedPayload;
        
        // Clean and decode private key
        String privateKey = PRIVATE_KEY.replace('-----BEGIN PRIVATE KEY-----', '')
                                     .replace('-----END PRIVATE KEY-----', '')
            						 .replace('\\n', '')
                                     .replace('\n', '')
            						 .trim();
        
        Blob privateKeyBlob = EncodingUtil.base64Decode(privateKey);
        
        // Sign using RSA-SHA256
        Blob signature;
        try {
            signature = Crypto.sign('RSA-SHA256', Blob.valueOf(input), privateKeyBlob);
        } catch (Exception e) {
            throw new GoogleAuthException('Error signing JWT: ' + e.getMessage());
        }
        
        String encodedSignature = base64UrlEncode(signature);
        
        // Create JWT
        String jwt = encodedHeader + '.' + encodedPayload + '.' + encodedSignature;
        
        // Exchange JWT for access token
        HttpRequest req = new HttpRequest();
        req.setEndpoint('https://oauth2.googleapis.com/token');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/x-www-form-urlencoded');
        
        String body = 'grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=' + jwt;
        req.setBody(body);
        
        Http http = new Http();
        HttpResponse res = http.send(req);
        
        if (res.getStatusCode() == 200) {
            Map<String, Object> tokenResponse = (Map<String, Object>)JSON.deserializeUntyped(res.getBody());
            return (String)tokenResponse.get('access_token');
        } else {
            System.debug('Token error: ' + res.getBody());
            throw new GoogleAuthException('Failed to get access token: ' + res.getStatusCode() + ' ' + res.getBody());
        }
    }
    
    // Helper method for base64url encoding (URL-safe base64)
    private static String base64UrlEncode(Blob input) {
        String base64 = EncodingUtil.base64Encode(input);
        // Make base64 URL safe
        return base64.replace('+', '-').replace('/', '_').replace('=', '');
    }
    
    public class GoogleAuthException extends Exception {}
}