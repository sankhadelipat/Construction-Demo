import { LightningElement, track } from 'lwc';
import getAllWorkers from '@salesforce/apex/WorkerAssignmentReportController.getAllWorkers';
import getWorkerAssignments from '@salesforce/apex/WorkerAssignmentReportController.getWorkerAssignments';
import { loadScript } from 'lightning/platformResourceLoader';
import ChartJS from '@salesforce/resourceUrl/ChartJS';

export default class WorkerAssignmentReport extends LightningElement {
    @track workerOptions = [];
    @track selectedWorkerId;
    @track assignments = [];
    @track nextAvailableDate = '';
    @track error;

    @track startDate;
    @track endDate;
    @track freeDateRanges = [];

    chart;
    chartJsInitialized = false;

    connectedCallback() {
        getAllWorkers()
            .then(result => {
                this.workerOptions = result.map(w => ({
                    label: w.Name,
                    value: w.Id
                }));
            })
            .catch(error => {
                this.error = this.normalizeError(error);
            });
    }

    renderedCallback() {
        if (this.chartJsInitialized) return;
        this.chartJsInitialized = true;
        loadScript(this, ChartJS)
            .then(() => {
                console.log('ChartJS Loaded');
            })
            .catch(error => {
                this.error = this.normalizeError(error);
            });
    }

    handleStartDateChange(event) {
        this.startDate = event.target.value;
        if (this.selectedWorkerId) {
            this.loadAssignments();
        }
    }

    handleEndDateChange(event) {
        this.endDate = event.target.value;
        if (this.selectedWorkerId) {
            this.loadAssignments();
        }
    }

    loadAssignments() {
        if (!this.selectedWorkerId) return;

        getWorkerAssignments({
            labourId: this.selectedWorkerId,
            startDate: this.startDate,
            endDate: this.endDate
        })
            .then(result => {
                const jobMap = new Map();

                result.forEach(a => {
                    const jobId = a.Job__c;
                    if (!jobId || !a.Job__r || !a.Job__r.Name) return;

                    if (!jobMap.has(jobId)) {
                        jobMap.set(jobId, {
                            jobId,
                            jobName: a.Job__r.Name,
                            start: new Date(a.Start_Date__c),
                            end: new Date(a.End_Date__c)
                        });
                    } else {
                        const existing = jobMap.get(jobId);
                        existing.start = new Date(Math.min(existing.start, new Date(a.Start_Date__c)));
                        existing.end = new Date(Math.max(existing.end, new Date(a.End_Date__c)));
                    }
                });

                this.assignments = Array.from(jobMap.values()).map(job => ({
                    Job__c: job.jobId,
                    Job__r: { Name: job.jobName },

                    // raw ISO for calculations (kept hidden from UI)
                    startRaw: job.start.toISOString().slice(0, 10),
                    endRaw: job.end.toISOString().slice(0, 10),

                    // formatted for display in the tiles
                    Start_Date__c: this.formatDate(job.start),
                    End_Date__c: this.formatDate(job.end)
                }));

                this.calculateNextFreeDate();
                this.calculateFreeDates(); // NEW
                this.renderPieChart();
            })
            .catch(error => {
                this.error = this.normalizeError(error);
                this.assignments = [];
                this.freeDateRanges = [];
            });
    }

    formatDate(dateObj) {
        return dateObj.toLocaleDateString('en-GB', {
            day: '2-digit',
            month: 'long',
            year: 'numeric'
        });
    }

    calculateNextFreeDate() {
        if (!this.assignments.length) {
            this.nextAvailableDate = 'Today';
            return;
        }

        const lastEnd = this.assignments.reduce((latest, a) => {
            const end = new Date(a.End_Date__c);
            return end > latest ? end : latest;
        }, new Date(0));

        this.nextAvailableDate = lastEnd.toISOString().slice(0, 10);
    }

    calculateFreeDates() {
        this.freeDateRanges = [];

        if (!this.startDate || !this.endDate) {
            return; // no filter set
        }

        const start = new Date(this.startDate);
        const end = new Date(this.endDate);

        // sort assignments by start date
        const sorted = [...this.assignments].sort(
            (a, b) => new Date(a.Start_Date__c) - new Date(b.Start_Date__c)
        );

        let current = new Date(start);

        sorted.forEach(job => {
            const jobStart = new Date(job.Start_Date__c);
            const jobEnd = new Date(job.End_Date__c);

            // gap before this job
            if (jobStart > current) {
                this.freeDateRanges.push({
                    id: current.getTime(),
                    start: this.formatDate(current),
                    end: this.formatDate(new Date(jobStart.getTime() - 86400000)) // one day before
                });
            }

            // move current pointer past this job
            if (jobEnd >= current) {
                current = new Date(jobEnd.getTime() + 86400000); // next day
            }
        });

        // final gap after last job
        if (current <= end) {
            this.freeDateRanges.push({
                id: current.getTime(),
                start: this.formatDate(current),
                end: this.formatDate(end)
            });
        }
    }

    /*renderPieChart() {
        const today = new Date();
        const daysInMonth = new Date(today.getFullYear(), today.getMonth() + 1, 0).getDate();

        let assignedDays = 0;
        this.assignments.forEach(a => {
            const start = new Date(a.Start_Date__c);
            const end = new Date(a.End_Date__c);
            const duration = (end - start) / (1000 * 60 * 60 * 24) + 1;
            assignedDays += Math.max(1, duration);
        });

        const freeDays = Math.max(0, daysInMonth - assignedDays);

        const ctx = this.template.querySelector('canvas').getContext('2d');
        if (this.chart) {
            this.chart.destroy();
        }
        this.chart = new Chart(ctx, {
            type: 'pie',
            data: {
                labels: ['Occupied Days', 'Free Days'],
                datasets: [{
                    data: [assignedDays, freeDays],
                    backgroundColor: ['#ff6384', '#36a2eb'],
                    borderRadius: 5,
                    hoverOffset: 8
                }]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                plugins: {
                    legend: {
                        position: 'bottom',
                        labels: {
                            color: '#333',
                            font: { size: 14 }
                        }
                    }
                }
            }
        });
    }*/
    renderPieChart() {
        // Helper: clamp to 00:00 local to avoid TZ drift
        const atMidnight = (d) => {
            const x = new Date(d);
            x.setHours(0, 0, 0, 0);
            return x;
        };

        // Determine analysis window: selected range OR current month
        let rangeStart, rangeEnd;
        if (this.startDate && this.endDate) {
            rangeStart = atMidnight(new Date(this.startDate));
            rangeEnd   = atMidnight(new Date(this.endDate));
        } else {
            const today = new Date();
            rangeStart = new Date(today.getFullYear(), today.getMonth(), 1);
            rangeEnd   = new Date(today.getFullYear(), today.getMonth() + 1, 0);
        }

        if (rangeEnd < rangeStart) {
            // guard: invalid range -> show empty chart
            rangeEnd = rangeStart;
        }

        // Build a set of occupied day keys (YYYY-MM-DD) within the range
        const occupied = new Set();
        const dayKey = (d) => d.toISOString().slice(0, 10);

        this.assignments.forEach(a => {
            // Prefer raw ISO date if present; else fall back to display string parsing
            const aStart = atMidnight(a.startRaw ? new Date(a.startRaw) : new Date(a.Start_Date__c));
            const aEnd   = atMidnight(a.endRaw   ? new Date(a.endRaw)   : new Date(a.End_Date__c));

            // Overlap with selected range
            const s = aStart > rangeStart ? aStart : rangeStart;
            const e = aEnd   < rangeEnd   ? aEnd   : rangeEnd;

            if (e >= s) {
                const cursor = new Date(s);
                while (cursor <= e) {
                    occupied.add(dayKey(cursor));
                    cursor.setDate(cursor.getDate() + 1);
                }
            }
        });

        // Total days in the selected range (inclusive)
        let totalDays = 0;
        {
            const cursor = new Date(rangeStart);
            while (cursor <= rangeEnd) {
                totalDays += 1;
                cursor.setDate(cursor.getDate() + 1);
            }
        }

        const assignedDays = occupied.size;
        const freeDays = Math.max(0, totalDays - assignedDays);

        // Render chart
        const canvas = this.template.querySelector('canvas.assignment-pie-chart') || this.template.querySelector('canvas');
        const ctx = canvas.getContext('2d');
        if (this.chart) {
            this.chart.destroy();
        }
        this.chart = new Chart(ctx, {
            type: 'pie',
            data: {
                labels: ['Occupied Days', 'Free Days'],
                datasets: [{
                    data: [assignedDays, freeDays],
                    backgroundColor: ['#ff6384', '#36a2eb'],
                    borderRadius: 5,
                    hoverOffset: 8
                }]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                plugins: {
                    legend: {
                        position: 'bottom',
                        labels: {
                            color: '#333',
                            font: { size: 14 }
                        }
                    },
                    tooltip: {
                        callbacks: {
                            footer: () => {
                                // Optional: show the analyzed range in tooltip footer
                                return `Range: ${rangeStart.toLocaleDateString()} → ${rangeEnd.toLocaleDateString()}`;
                            }
                        }
                    }
                }
            }
        });
    }

    handleWorkerClick(event) {
        const selectedName = event.currentTarget.textContent.trim();
        const selected = this.workerOptions.find(w => w.label === selectedName);
        if (selected && selected.value !== this.selectedWorkerId) {
            this.selectedWorkerId = selected.value;
            this.loadAssignments();
        }
    }

    normalizeError(error) {
        if (Array.isArray(error?.body)) {
            return error.body.map(e => e.message).join(', ');
        } else if (typeof error?.body?.message === 'string') {
            return error.body.message;
        } else if (typeof error?.message === 'string') {
            return error.message;
        }
        return 'Unknown error occurred';
    }
}