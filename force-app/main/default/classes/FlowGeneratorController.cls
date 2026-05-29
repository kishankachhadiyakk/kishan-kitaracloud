/**@@
#APEX CLASS NAME  : FlowGeneratorController
#DESCRIPTION      : This Apex class is used to create Record-Triggered Flows via Tooling API for any SObject.
@@**/
public with sharing class FlowGeneratorController {
    /**@@
#Method Name   : getSObjectNames
#DESCRIPTION   : Fetches all creatable & updateable SObjects to allow flow generation.
#Return Type   : List<String>
@@**/
    @AuraEnabled(cacheable=true)
    public static List<String> getSObjectNames() {
        List<String> objectNames = new List<String>();
        
        for (Schema.SObjectType t : Schema.getGlobalDescribe().values()) {
            Schema.DescribeSObjectResult d = t.getDescribe();
            if (d.isCreateable() && d.isUpdateable() &&
                !d.getName().endsWith('__Share') &&
                !d.getName().endsWith('__Tag') &&
                !d.getName().contains('ChangeEvent')) {
                    objectNames.add(d.getName());
                }
        }
        
        objectNames.sort();
        return objectNames;
    }
    
    /**@@
#Method Name   : createFlow
#DESCRIPTION   : Creates a Record-Triggered Flow via Tooling API for a given SObject with FieldHistoryTrackerService integration.
#Param         : objectName (e.g., 'Account')
#Return Type   : String
@@**/
    @AuraEnabled
    public static String createFlow(String objectName) {
        try{
            String objName = objectName;
            
            if (objName.startsWith('SBQQ__')) {
                objName = objName.replaceFirst('SBQQ__', '');
            }
            
            // Remove __c suffix if present
            if (objName.endsWith('__c')) {
                objName = objName.substring(0, objName.length() - 3);
            }
            
            String flowName = objName + '_FieldHistory-1';
            // More precise query to check for exact flow name
            List<FlowDefinitionView> existingFlows = [
                SELECT Id, Label, ProcessType, TriggerType 
                FROM FlowDefinitionView 
                WHERE Label = :flowName
                LIMIT 1
            ];
            
            System.debug('Checking for existing flow with label: ' + flowName);
            System.debug('existingFlows@@' + existingFlows);
            
            // Check if flow already exists
            if (!existingFlows.isEmpty()) {
                String errorMessage = 'A flow with the label "' + flowName + '" already exists.';
                System.debug('Flow already exists: ' + errorMessage);
                throw new AuraHandledException(errorMessage);
            }
            
            System.debug('No existing flow found. Proceeding with creation...');
            
            Map<String, Object> payload = new Map<String, Object>{
                'FullName' => flowName,
                    'Metadata' => new Map<String, Object>{
                        'apiVersion' => 61.0,
                            'description' => 'Record-Triggered Flow for ' + objectName + ' with Change Logger Apex Action',
                            'label' => flowName,
                            'processType' => 'AutoLaunchedFlow',
                            'start' => new Map<String, Object>{
                                'locationX' => 50,
                                    'locationY' => 50,
                                    'object' => objectName,
                                    'recordTriggerType' => 'Update',
                                    'triggerType' => 'RecordAfterSave',
                                    'connector' => new Map<String, Object>{
                                        'targetReference' => 'Add_New_Record_to_Collection'
                                            }
                            },
                                'variables' => new List<Object>{
                                    new Map<String, Object>{
                                        'name' => 'recordCollection',
                                            'dataType' => 'SObject',
                                            'isCollection' => true,
                                            'isInput' => false,
                                            'isOutput' => false,
                                            'objectType' => objectName
                                            },
                                                new Map<String, Object>{
                                                    'name' => 'oldRecordCollection',
                                                        'dataType' => 'SObject',
                                                        'isCollection' => true,
                                                        'isInput' => false,
                                                        'isOutput' => false,
                                                        'objectType' => objectName
                                                        }
                                },
                                    'assignments' => new List<Object>{
                                        new Map<String, Object>{
                                            'name' => 'Add_New_Record_to_Collection',
                                                'label' => 'Add New Record to Collection',
                                                'locationX' => 50,
                                                'locationY' => 100,
                                                'assignmentItems' => new List<Object>{
                                                    new Map<String, Object>{
                                                        'assignToReference' => 'recordCollection',
                                                            'operator' => 'Add',
                                                            'value' => new Map<String, Object>{
                                                                'elementReference' => '$Record'
                                                                    }
                                                    }
                                                },
                                                    'connector' => new Map<String, Object>{
                                                        'targetReference' => 'Add_Old_Record_to_Collection'
                                                            }
                                        },
                                            new Map<String, Object>{
                                                'name' => 'Add_Old_Record_to_Collection',
                                                    'label' => 'Add Old Record to Collection',
                                                    'locationX' => 50,
                                                    'locationY' => 150,
                                                    'assignmentItems' => new List<Object>{
                                                        new Map<String, Object>{
                                                            'assignToReference' => 'oldRecordCollection',
                                                                'operator' => 'Add',
                                                                'value' => new Map<String, Object>{
                                                                    'elementReference' => '$Record__Prior'
                                                                        }
                                                        }
                                                    },
                                                        'connector' => new Map<String, Object>{
                                                            'targetReference' => 'Log_Record_Changes'
                                                                }
                                            }
                                    },
                                        'actionCalls' => new List<Object>{
                                            new Map<String, Object>{
                                                'name' => 'Log_Record_Changes',
                                                    'label' => 'Log Record Changes',
                                                    'locationX' => 50,
                                                    'locationY' => 200,
                                                    'actionName' => 'FieldHistoryTrackerService',
                                                    'actionType' => 'apex',
                                                    'inputParameters' => new List<Object>{
                                                        new Map<String, Object>{
                                                            'name' => 'objectApiName',
                                                                'value' => new Map<String, Object>{ 
                                                                    'stringValue' => objectName 
                                                                        }
                                                        },
                                                            new Map<String, Object>{
                                                                'name' => 'newRecords',
                                                                    'value' => new Map<String, Object>{ 
                                                                        'elementReference' => 'recordCollection' 
                                                                            }
                                                            },
                                                                new Map<String, Object>{
                                                                    'name' => 'oldRecords',
                                                                        'value' => new Map<String, Object>{ 
                                                                            'elementReference' => 'oldRecordCollection' 
                                                                                }
                                                                }
                                                    },
                                                        'dataTypeMappings' => new List<Object>{
                                                            new Map<String, Object>{
                                                                'typeName' => 'T__newRecords',
                                                                    'typeValue' => objectName
                                                                    },
                                                                        new Map<String, Object>{
                                                                            'typeName' => 'T__oldRecords',
                                                                                'typeValue' => objectName
                                                                                }
                                                        },'faultConnector' => new Map<String, Object>{
                                                            'targetReference' => 'Log_Exception'
                                                                }
                                            },
                                                new Map<String, Object>{
                                                    'name' => 'Log_Exception',
                                                        'label' => 'Log Exception',
                                                        'locationX' => 100,
                                                        'locationY' => 250,
                                                        'actionName' => 'FlowExceptionLog',
                                                        'actionType' => 'apex',
                                                        'inputParameters' => new List<Object>{
                                                            new Map<String, Object>{
                                                                'name' => 'FlowAPIName',
                                                                    'value' => new Map<String, Object>{ 'stringValue' => flowName }
                                                            },
                                                                new Map<String, Object>{
                                                                    'name' => 'LogEntryMessage',
                                                                        'value' => new Map<String, Object>{ 'stringValue' => flowName }
                                                                },
                                                                    new Map<String, Object>{
                                                                        'name' => 'FlowFaultMessage',
                                                                            'value' => new Map<String, Object>{ 'elementReference' => '$Flow.FaultMessage' }
                                                                    },
                                                                        new Map<String, Object>{
                                                                            'name' => 'RecordID',
                                                                                'value' => new Map<String, Object>{ 'elementReference' => '$Record.Id' }
                                                                        }
                                                        }
                                                }
                                        },
                                            'status' => 'Active'
                                            }
            };
                
                // HTTP request to Tooling API endpoint
                HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:ToolingAPI_NC/services/data/v61.0/tooling/sobjects/Flow');
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setTimeout(120000); // Set timeout to 2 minutes
            
            // Debug the payload before sending
            String jsonPayload = JSON.serialize(payload);
            System.debug('Flow creation payload: ' + jsonPayload);
            req.setBody(jsonPayload);
            
            Http http = new Http();
            HttpResponse res = http.send(req);
            
            System.debug('HTTP Response Status: ' + res.getStatusCode());
            System.debug('HTTP Response Body: ' + res.getBody());
            
            if (res.getStatusCode() == 201 || res.getStatusCode() == 200) {
                return 'Flow created successfully: ' + flowName;
            } else {
                System.debug('Tooling API error: ' + res.getBody());
                throw new AuraHandledException('Failed to create flow. Status: ' + res.getStatus() + ' Body: ' + res.getBody());
            }
            
        } catch (AuraHandledException e) {
            // Re-throw AuraHandledException as-is
            throw e;
        } catch (Exception e) {
            System.debug('Unexpected exception: ' + e.getMessage());
            System.debug('Stack trace: ' + e.getStackTraceString());
            NileException.logException(e);
            throw new AuraHandledException('Unexpected error during flow creation: ' + e.getMessage());
        }
    }
}