({
    checkFields: function(component, callback) {
        var recordId = component.get("v.recordId");
        if (recordId) { 
            var checkStage = component.get("c.checkOpportunityStage");
            checkStage.setParams({
                "recordId": recordId
            });
            checkStage.setCallback(this, function(response) {
                var stage = response.getState();
                if (stage === "SUCCESS") {
                    var stageIsPropose = response.getReturnValue();
                    console.log('checkOpportunityStage result: ' + stageIsPropose);
                    component.set("v.isProposeStage", stageIsPropose);
                } else {
                    var errors = response.getError();
                    console.error('Error checking stage:', errors && errors[0] ? errors[0].message : 'Unknown error');
                }
                
                if (callback) {
                    callback();
                }
            });
            
            $A.enqueueAction(checkStage);
            
            
            
            var action = component.get("c.getAcvOrWelEmailIsNull");
            action.setParams({
                "recordId": recordId
            });
            
            action.setCallback(this, function(response) {
                var state = response.getState();                
                if (state === "SUCCESS") {
                    var fieldIsBlank = response.getReturnValue();                    
                    // More detailed debugging
                    if (fieldIsBlank === undefined) {
                        console.error('Return value is undefined!');
                    } else if (fieldIsBlank === null) {
                        console.error('Return value is null!');
                    }
                    
                    component.set("v.isAcvOrWelEmailIsNull", fieldIsBlank);
                } else {
                    var errors = response.getError();
                    console.error('Error checking fields:', 
                                  errors && errors[0] ? errors[0].message : 'Unknown error');
                    // Default to true to be safe when there's an error
                    component.set("v.isAcvOrWelEmailIsNull", true);
                }
                
                // Mark fields as checked
                component.set("v.fieldsChecked", true);
                
                
                // Call the callback if provided
                if (callback) {
                    callback();
                }
            });
            
            $A.enqueueAction(action);
            
        } else {
            component.set("v.fieldsChecked", true);
            if (callback) {
                callback();
            }
        }
    },
    
    processRecordUpdate: function(component, eventParams) {
        var isAcvOrWelEmailIsNull = component.get("v.isAcvOrWelEmailIsNull");
        var isProposeStage = component.get("v.isProposeStage");
        console.log('isProposeStage=====>'+isProposeStage);
        console.log('isAcvOrWelEmailIsNull=====>' + isAcvOrWelEmailIsNull);
        if(isProposeStage && isAcvOrWelEmailIsNull){
            component.set("v.targetFlowName", component.get("v.loadFlowName"));
            component.set("v.openModal", true);
            this.processChangeEvent(component, eventParams);
        }
        // Only proceed if at least one field is null
        if (isAcvOrWelEmailIsNull) {   
            
            // Check if we have specific field conditions
            if (component.get("v.fieldChange") && component.get("v.fieldValue")) {
                component.set("v.isChangedRecord", true);
                
                // Check if we're handling a change event with the specific field we care about
                console.log('eventParams.changeType=====>' + eventParams.changeType);
                if (eventParams.changedFields && eventParams.changeType === "CHANGED") {
                    var changed = JSON.parse(JSON.stringify(eventParams.changedFields));
                    var fieldCompare = component.get("v.fieldCompare");
                    
                    if (changed[fieldCompare]) {
                        var newValue = changed[fieldCompare].value;
                        var expectedValue = component.get("v.fieldValue");
                        
                        // Normalize both values to strings for comparison
                        var normalizedNewValue = String(newValue).trim();
                        var normalizedExpectedValue = String(expectedValue).trim();
                        
                        if (normalizedNewValue === normalizedExpectedValue) {
                            component.set("v.targetFlowName", component.get("v.editFlowName"));
                            this.processChangeEvent(component, eventParams);
                        } else {
                        }
                    } else {
                        console.log('Field ' + fieldCompare + ' not found in changed fields');
                    }
                } else {
                    console.log('Not a change event or no changed fields available');
                }
            } else {                
                // Set the flow to use based on the event type
                if (eventParams.changeType === "CHANGED" || eventParams.changeType === "LOADED") {
                    console.log('Detected change or load event, launching flow...');
                    component.set("v.targetFlowName", component.get("v.loadFlowName"));
                    this.processChangeEvent(component, eventParams);
                }
            }
        }
    },
    
    processChangeEvent: function(component, eventParams) {
        
        if (eventParams.changeType === "CHANGED" || eventParams.changeType === "LOADED") {
            this.callFlow(component, eventParams);
        } else if (eventParams.changeType === "REMOVED") {
            var targetUrl = '/flow/' + component.get("v.targetFlowName") + '?recordId=' + component.get("v.recordId");
            window.open(targetUrl);
        }
    },
    
    callFlow: function(component, eventParams) {
        var flowApiName = component.get("v.targetFlowName");
        console.log('flowApiName==' + flowApiName);
        if (!flowApiName) {
            
            console.error('No flow API name specified, cannot launch flow');
            return;
        }
        
        if (component.get("v.launchMode") === 'Modal') {
            component.set('v.openModal', true);
            
            var inputVariable = [{
                name: "recordId",
                type: "String",
                value: component.get("v.recordId")
            }];
            console.log('inputVariable==' + inputVariable);
            try {
                var flow = component.find("flow");
                if (flow) {
                    flow.startFlow(flowApiName, inputVariable);
                    
                } else {
                    console.error('Flow component not found');
                }
            } catch (error) {
                console.error('Error starting flow: ' + error.message);
            }
        } else {
            var workspaceAPI = component.find("workspace");
            
            try {
                workspaceAPI.isConsoleNavigation().then(function(response) {
                    if (response) {
                        workspaceAPI.getFocusedTabInfo()
                        .then(function(response) {
                            var targetUrl = '/flow/' + component.get("v.targetFlowName") + '?recordId=' + component.get("v.recordId");
                            workspaceAPI.openSubtab({
                                parentTabId: response.tabId,
                                url: targetUrl,
                                focus: true
                            }).then(function(result) {
                            }).catch(function(error) {
                                console.error('Error opening subtab: ' + JSON.stringify(error));
                                // Fallback to window.open if subtab fails
                                window.open(targetUrl);
                            });
                        })
                        .catch(function(error) {
                            console.error('Error getting focused tab: ' + JSON.stringify(error));
                            // Fallback
                            var targetUrl = '/flow/' + component.get("v.targetFlowName") + '?recordId=' + component.get("v.recordId");
                            window.open(targetUrl);
                        });
                    } else {
                        var targetUrl = '/flow/' + component.get("v.targetFlowName") + '?recordId=' + component.get("v.recordId");
                        window.open(targetUrl);
                    }
                }).catch(function(error) {
                    console.error('Error checking console navigation: ' + JSON.stringify(error));
                    // Fallback
                    var targetUrl = '/flow/' + component.get("v.targetFlowName") + '?recordId=' + component.get("v.recordId");
                    window.open(targetUrl);
                });
            } catch (error) {
                console.error('Error with workspace API: ' + error.message);
                // Fallback
                var targetUrl = '/flow/' + component.get("v.targetFlowName") + '?recordId=' + component.get("v.recordId");
                window.open(targetUrl);
            }
        }
    }
})