suppressPackageStartupMessages({library(ggplot2);library(patchwork)})
# Sci Rep figures from the final-panel results. Sans-serif fonts, bold lowercase panel letters,
# white background, no explanatory text inside the panels (captions carry the interpretation).
f<-gsub('~\\+~',' ',sub('^--file=','',grep('^--file=',commandArgs(FALSE),value=TRUE)[1]));H<-normalizePath(dirname(f));R<-normalizePath(file.path(H,'..'))
o<-file.path(R,'results');out<-file.path(R,'figures');dir.create(out,recursive=TRUE,showWarnings=FALSE)
d<-read.csv(file.path(o,'baseline_panel.csv'));bd<-min(d$time_idx[d$period=='Post'])
th<-function(b=10)theme_classic(base_size=b,base_family='Helvetica')+theme(plot.tag=element_text(face='bold',size=b+1),plot.background=element_rect(fill='white',colour=NA))
# Figure 1: weekly series
lab<-c(raw_cases='Reported patients',avg_temp='Mean temperature (°C)',humidity='Relative humidity (%)',pm10='PM10 (µg/m³)')
ps<-lapply(names(lab),function(v)ggplot(d,aes(x=time_idx,y=.data[[v]]))+geom_line(linewidth=.35,colour='#204c79')+geom_vline(xintercept=bd-0.5,linetype=2,linewidth=.35,colour='gray40')+scale_x_continuous(breaks=c(1,d$time_idx[d$week==1&d$year%%5==0]),labels=c(2005,d$year[d$week==1&d$year%%5==0]))+labs(x=NULL,y=lab[[v]])+th())
ps[[4]]<-ps[[4]]+labs(x='Year (weekly series, 2005–2024)')
f1<-wrap_plots(ps,ncol=1)+plot_annotation(tag_levels='a')
ggsave(file.path(out,'Figure_1.png'),f1,width=7,height=7.5,dpi=300);ggsave(file.path(out,'Figure_1.tiff'),f1,width=7,height=7.5,dpi=300,compression='lzw')
# Figure 2: outbreak influence on seasonal curves and direct period contrasts
d$replaced<-d$raw_cases;v<-read.csv(file.path(o,'seasonal_replacement_values.csv'))
for(i in which(v$scenario=='seasonal_window_0'))d$replaced[d$year==v$year[i]&d$week==v$week[i]]<-v$integer_value[i]
a<-aggregate(cbind(raw_cases,replaced)~period+week,d,mean);qs<-list()
for(per in c('Pre','Post')){x<-a[a$period==per,];z<-rbind(data.frame(week=x$week,cases=x$raw_cases,curve='Observed'),data.frame(week=x$week,cases=x$replaced,curve='Outbreak weeks replaced'))
 qs[[per]]<-ggplot(z,aes(week,cases,colour=curve))+geom_line(linewidth=.5)+scale_colour_manual(values=c('#204c79','#bf6326'))+scale_x_continuous(breaks=seq(0,52,13))+labs(x='Week of year',y='Mean weekly patients',title=if(per=='Pre')'Earlier period (2005–2020 week 8)' else 'Later period (2020 week 9–2024)',colour=NULL)+th(9)+theme(legend.position='bottom',plot.title=element_text(size=9))}
cc<-read.csv(file.path(o,'replacement_contrast.csv'));pc<-read.csv(file.path(o,'professor_contrast.csv'))
cc<-rbind(cc,pc[pc$scenario%in%c('all_years_same_week','local_two_neighbours'),])
cc$label<-factor(cc$scenario,levels=rev(c('observed','seasonal_window_0','seasonal_window_1','all_years_same_week','local_two_neighbours')),labels=rev(c('Observed counts','Same-week donors','Three-week donors','All-year donors','Neighbouring weeks')))
qs[[3]]<-ggplot(cc,aes(ratio,label))+geom_vline(xintercept=1,linetype=2,linewidth=.35,colour='gray40')+geom_errorbar(aes(xmin=lo,xmax=hi),width=.2,linewidth=.4,orientation='y')+geom_point(size=1.8)+scale_x_continuous(breaks=seq(0.9,1.3,0.1))+labs(x='Later / earlier ratio of cumulative\ntemperature rate ratios (lags 0–4)',y=NULL)+th(9)
f2<-(qs[[1]]|qs[[2]]|qs[[3]])+plot_annotation(tag_levels='a')
ggsave(file.path(out,'Figure_2.png'),f2,width=7.5,height=3.1,dpi=300);ggsave(file.path(out,'Figure_2.tiff'),f2,width=7.5,height=3.1,dpi=300,compression='lzw')
cat('figures written to',out,'\n')
