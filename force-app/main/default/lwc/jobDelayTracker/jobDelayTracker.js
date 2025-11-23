import { LightningElement, track } from 'lwc';
import updateAndReturnDelayedProjects from '@salesforce/apex/ProjectDelayController.updateAndReturnDelayedProjects';

export default class JobDelayTracker extends LightningElement {
    @track jobs = [];
    isLoading = true;
    showNoData = false;

    columns = [
        {
            label: '🔗 Job Name',
            fieldName: 'jobLink',
            type: 'url',
            typeAttributes: { label: { fieldName: 'Name' }, target: '_blank' }
        },
        { label: '📅 Start Date', fieldName: 'Date__c', type: 'date' },
        { label: '📆 Projected Completion', fieldName: 'Projected_Completion_Date__c', type: 'date' },
        //{ label: '📊 Progress', fieldName: 'Progress_Bar__c' },
        { label: 'Quoted Hours', fieldName: 'Quoted_Hours__c', type: 'number'},
        {
            label: '⚠️ Status',
            fieldName: 'Stage__c',
            cellAttributes: {
                class: { fieldName: 'statusClass' }
            }
        },
        {
            label: '👷 Workers Needed',
            fieldName: 'Workers_Needed__c',
            type: 'number',
            cellAttributes: { alignment: 'left' }
        }
    ];

    connectedCallback() {
        this.fetchDelayedJobs();
    }

    fetchDelayedJobs() {
        this.isLoading = true;

        updateAndReturnDelayedProjects()
            .then(data => {
                this.jobs = data.map(job => ({
                    ...job,
                    jobLink: `/lightning/r/Job__c/${job.Id}/view`,
                    statusClass: job.Stage__c === 'Delayed' ? 'slds-text-color_error' : 'slds-text-color_success'
                }));
                this.showNoData = this.jobs.length === 0;
                this.isLoading = false;
            })
            .catch(error => {
                console.error('❌ Apex Error:', error);
                this.showNoData = true;
                this.isLoading = false;
            });
    }
}