import { LightningElement, wire, track } from 'lwc';
import getProjectStageData from '@salesforce/apex/ProjectStageChartController.getProjectStageData';
import { loadScript } from 'lightning/platformResourceLoader';
import chartjs from '@salesforce/resourceUrl/ChartJS';

export default class ProjectStageChart extends LightningElement {
    chart;
    chartjsInitialized = false;
    @track legendItems = [];
    chartJsLoaded = false;

    @wire(getProjectStageData)
    wiredData({ error, data }) {
        if (data) {
            const labels = data.map(item => item.status);
            const values = data.map(item => item.count);
            this.quotesByStage = data.map(item => item.quotes || []);
            const colors = ['#e74c3c', '#3498db', '#2ecc71', '#e67e22', '#9b59b6', '#1abc9c'];
            const total = values.reduce((sum, val) => sum + val, 0);

            this.legendItems = labels.map((label, index) => ({
                label,
                percentage: total ? ((values[index] / total) * 100).toFixed(1) : 0,
                colorStyle: `background-color: ${colors[index]};`
            }));

            this.renderDonutChart(labels, values, colors);
        } else if (error) {
            console.error('Error fetching chart data:', error);
        }
    }

    renderedCallback() {
        if (this.chartjsInitialized) return;
        this.chartjsInitialized = true;

        loadScript(this, chartjs)
            .then(() => {
                this.chartJsLoaded = true;
            })
            .catch(error => console.error('Error loading ChartJS:', error));
    }

    renderDonutChart(labels, values, colors) {
        if (!this.chartJsLoaded) return;

        const ctx = this.template.querySelector('canvas.donut-chart').getContext('2d');
        if (this.chart) {
            this.chart.destroy();
        }

        this.chart = new window.Chart(ctx, {
            type: 'doughnut',
            data: {
                labels,
                datasets: [{
                    data: values,
                    backgroundColor: colors,
                    borderWidth: 0
                }]
            },
            options: {
                responsive: true,
                plugins: {
                    legend: { display: false },
                    tooltip: {
                        callbacks: {
                            label: (context) => {
                                const index = context.dataIndex;
                                const stage = labels[index];
                                const count = values[index];
                                const quotes = this.quotesByStage[index] || [];

                                // First line = Stage + count
                                let lines = [`${stage}: ${count}`];

                                // Each quote name on a new line
                                quotes.forEach(q => lines.push(`• ${q}`));

                                return lines;
                            }
                        }
                    }
                },
                cutout: '70%'
            }
        });
    }
}