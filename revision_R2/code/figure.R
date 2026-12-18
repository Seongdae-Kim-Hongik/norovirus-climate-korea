suppressPackageStartupMessages({library(ggplot2);library(patchwork)})
out='results'
d=read.csv('results/baseline_panel.csv')
d$cases=d$raw_cases;d$t=d$year+(d$week-1)/52
th<-theme_classic(base_size=11)+theme(plot.tag=element_text(face='bold',size=26.4),axis.title.y=element_text(size=10),legend.position='bottom')
p<-list();vars<-c('cases','avg_temp','humidity','precipitation','pm10');labs<-c('Reported patients','Temperature (°C)','Relative humidity (%)','Precipitation (mm/day)','PM10 (µg/m³)')
for(i in seq_along(vars)){p[[i]]<-ggplot(d,aes(x=t,y=.data[[vars[i]]]))+geom_line(linewidth=.3,color='#21566d')+geom_vline(xintercept=2020+8/52,linetype=2,color='gray40')+labs(x=if(i==5)'Year'else NULL,y=labs[i],tag=LETTERS[i])+th;if(i==1)p[[i]]<-p[[i]]+annotate('text',x=c(2007,2022.7),y=c(1695,1050),label=c('2006 W25','2024 W27'),size=3)}
a=read.csv('results/rain_audit.csv')
p[[4]]=p[[4]]+annotate('label',x=2015,y=max(d$precipitation)*1.22,label=sprintf('%.1f%% of station-days blank, coded as zero',a$blank_pct[a$sample=='shown']),size=2.75,linewidth=0,fill='white')
f1=wrap_plots(p,ncol=1)
ggsave(file.path(out,'SciRep_Figure_1.tiff'),f1,width=7,height=9,dpi=600,compression='lzw')
ggsave(file.path(out,'SciRep_Figure_1.png'),f1,width=7,height=9,dpi=200)
