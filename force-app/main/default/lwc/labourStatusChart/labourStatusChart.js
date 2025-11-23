import { LightningElement, track } from 'lwc';
import getLabourStatusData from '@salesforce/apex/LabourStatusController.getLabourStatusData';
import ChartJS from '@salesforce/resourceUrl/ChartJS';
import { loadScript } from 'lightning/platformResourceLoader';

export default class LabourStatusChart extends LightningElement {
    @track assigned = [];
    @track available = [];
    @track unavailable = [];

    assignedExpanded = false;
    availableExpanded = false;

    chartRendered = false;
    chart;

    fromDate = new Date(new Date().getFullYear(), new Date().getMonth(), 1).toISOString().split('T')[0];
    toDate = new Date(new Date().getFullYear(), new Date().getMonth() + 1, 0).toISOString().split('T')[0];

    connectedCallback() {
        this.fetchData();
    }

    fetchData() {
        getLabourStatusData({ fromDate: this.fromDate, toDate: this.toDate })
            .then(result => {
                this.assigned = result.assigned;
                this.available = result.available;
                this.unavailable = result.unavailable;
                this.renderChart();
            })
            .catch(error => {
                console.error('Error fetching labour data:', error);
            });
    }

    renderedCallback() {
        if (this.chartRendered) return;
        this.chartRendered = true;

        loadScript(this, ChartJS).then(() => {
            this.renderChart();
        });
    }

    renderChart() {
        if (!this.template.querySelector('canvas') || !window.Chart) return;

        const ctx = this.template.querySelector('canvas').getContext('2d');

        if (this.chart) {
            this.chart.destroy();
        }

        this.chart = new window.Chart(ctx, {
            type: 'doughnut',
            data: {
                labels: ['Assigned', 'Available'],
                datasets: [{
                    data: [this.assigned.length, this.available.length],
                    backgroundColor: ['#36A2EB', '#FFCE56'],
                }]
            },
            options: {
                responsive: true,
                legend: { position: 'bottom' },
            }
        });
    }

    exportCSV() {
        let csvContent = 'data:text/csv;charset=utf-8,';
        csvContent += 'Status,Name,Available From\n';

        this.assigned.forEach(worker => {
            csvContent += `Assigned,${worker.name},${worker.availableFrom}\n`;
        });

        this.available.forEach(worker => {
            csvContent += `Available,${worker.name},\n`;
        });

        const encodedUri = encodeURI(csvContent);
        const link = document.createElement('a');
        link.setAttribute('href', encodedUri);
        link.setAttribute('download', 'Labour_Status_Report.csv');
        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);
    }

    // Display logic
    get assignedView() {
        return this.assignedExpanded ? this.assigned : this.assigned.slice(0, 3);
    }

    get availableView() {
        return this.availableExpanded ? this.available : this.available.slice(0, 3);
    }

    get showAssignedToggle() {
        return this.assigned.length > 3;
    }

    get showAvailableToggle() {
        return this.available.length > 3;
    }

    toggleAssigned(event) {
        event.preventDefault();
        this.assignedExpanded = !this.assignedExpanded;
    }

    toggleAvailable(event) {
        event.preventDefault();
        this.availableExpanded = !this.availableExpanded;
    }

    get isWorkerShort() {
        return this.assigned.length + this.available.length < 5;
    }

    get assignedToggleLabel() {
        return this.assignedExpanded ? 'View Less' : 'View More';
    }

    get availableToggleLabel() {
        return this.availableExpanded ? 'View Less' : 'View More';
    }
}