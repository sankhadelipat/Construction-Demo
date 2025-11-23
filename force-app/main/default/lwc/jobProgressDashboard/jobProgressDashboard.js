import { LightningElement, track, wire } from 'lwc';
import getJobs from '@salesforce/apex/JobController.getJobs';

export default class JobProgressDashboard extends LightningElement {
    @track jobOptions = [];
    @track selectedJobId;
    @track selectedJobRecord;

    @wire(getJobs)
    wiredJobs({ error, data }) {
        if (data) {
            this.jobOptions = data.map(job => ({
                label: job.Name,
                value: job.Id
            }));
            this.jobsMap = new Map(data.map(job => [job.Id, job]));
        } else if (error) {
            console.error('Error fetching jobs', error);
        }
    }

    handleJobChange(event) {
        this.selectedJobId = event.detail.value;
        this.selectedJobRecord = this.jobsMap.get(this.selectedJobId);
    }
}