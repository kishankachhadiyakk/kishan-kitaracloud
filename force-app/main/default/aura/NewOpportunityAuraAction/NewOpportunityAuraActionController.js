({
    handleSuccess : function(component, event, helper) {
        component.find('notifLib').showToast({
            "variant": "success",
            "title": "Opportunity Created",
            "message": ""
        });
        
        var recordId  = event.getParam("id");
        var navEvt = $A.get("e.force:navigateToSObject");
        navEvt.setParams({
            "recordId": recordId ,
            "slideDevName": "detail"
        });
        navEvt.fire();
    },
    handleCancel : function(component,event,helper){
        var navEvent = $A.get("e.force:navigateToList");
        navEvent.setParams({
            "listViewId": "Recent",
            "listViewName": "Recently Viewed",
            "scope": "Opportunity"
        });
        navEvent.fire();
    },
    handleError: function (cmp, event, helper) {
        cmp.find('notifLib').showToast({
            "title": "Something has gone wrong!",
            "message": event.getParam("message"),
            "variant": "error"
        });
    }
    
})