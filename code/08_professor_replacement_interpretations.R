suppressPackageStartupMessages({library(mgcv);library(dlnm)})
root<-normalizePath(file.path(dirname(gsub('~\\+~',' ',sub('^--file=', '', grep('^--file=', commandArgs(FALSE), value=TRUE)[1]))), '..'));out<-file.path(root,'results');d<-readRDS(file.path(out,'baseline_panel.rds'));d$cases<-d$raw_cases
if('corrected'%in%commandArgs(TRUE)){d<-read.csv(file.path(root,'data/national_count_corrected_sensitivity.csv'));d$period<-factor(d$period,levels=c('Pre','Post'));out<-file.path(out,'national_corrected');dir.create(out,showWarnings=FALSE)}
set.seed(260923)
scenarios<-list();replacement<-list()
# Additional, explicitly labelled interpretations of the advisor's seasonal replacement request.
# All-period donors remove the implementation's same-period restriction.
# Local three-week averaging includes the focal observed week, as literally stated in the meeting;
# it is attenuation, not removal of outbreak influence. Neighbours-only is a separate sensitivity.
# Calendar-month donors: weeks whose mid-week date falls in the same calendar month as the focal week
# (weeks are 7-day blocks from 1 January; the reference year only maps week to month).
mon<-function(w)as.integer(format(as.Date('2001-01-01')+(w-1)*7+3,'%m'))
for(sn in c('all_years_same_week','all_years_three_weeks','local_three_including_peak','local_two_neighbours','same_month_same_period','same_month_all_years')){
 dd<-d
 for(i in which(d$year==2006&d$week==25|d$year==2024&d$week==27)){
  donors<-switch(sn,
   all_years_same_week=d$year!=d$year[i]&d$week==d$week[i],
   all_years_three_weeks=d$year!=d$year[i]&abs(d$week-d$week[i])<=1,
   local_three_including_peak=d$year==d$year[i]&abs(d$week-d$week[i])<=1,
   local_two_neighbours=d$year==d$year[i]&abs(d$week-d$week[i])==1,
   same_month_same_period=d$year!=d$year[i]&d$period==d$period[i]&mon(d$week)==mon(d$week[i]),
   same_month_all_years=d$year!=d$year[i]&mon(d$week)==mon(d$week[i]))
  stopifnot(sum(donors)>0,all(is.finite(d$raw_cases[donors])))
  value<-mean(d$raw_cases[donors]);dd$cases[i]<-floor(value+0.5)
  replacement[[length(replacement)+1]]<-data.frame(scenario=sn,year=d$year[i],week=d$week[i],original=d$raw_cases[i],donor_weeks=sum(donors),donor_years=length(unique(d$year[donors])),mean=value,integer_value=dd$cases[i])
 }
 scenarios[[sn]]<-dd
}
write.csv(do.call(rbind,replacement),file.path(out,'professor_replacement_values.csv'),row.names=FALSE)
results<-list();fits<-list();season<-list();heat<-list();contrast<-list()
for(sn in names(scenarios)){
 dd<-scenarios[[sn]]
 for(per in c('Pre','Post')){
  x<-dd[dd$period==per,];a<-aggregate(cases~week,x,mean);ang<-2*pi*(a$week-1)/52;z<-sum(a$cases*exp(1i*ang));season[[length(season)+1]]<-data.frame(scenario=sn,period=per,total=sum(x$cases),peak=a$week[which.max(a$cases)],COM=(Arg(z)%%(2*pi))*52/(2*pi)+1,MVL=Mod(z)/sum(a$cases))
  cb<-crossbasis(x$avg_temp,lag=8,argvar=list(fun='lin'),arglag=list(fun='integer'))
  m<-gam(cases~cb+sin52+cos52+sin26+cos26+s(time_idx,k=if(per=='Post')10 else 30)+humidity_lag7+pm10_lag8+precipitation_lag7,data=x,family=nb(),method='REML')
  pr<-crosspred(cb,m,at=1,cen=0,cumul=TRUE)
  results[[length(results)+1]]<-data.frame(scenario=sn,period=per,lag=0:8,pct=100*(pr$cumRRfit[1,]-1),lo=100*(pr$cumRRlow[1,]-1),hi=100*(pr$cumRRhigh[1,]-1))
  fits[[length(fits)+1]]<-data.frame(scenario=sn,model=paste0('DLNM_',per),converged=m$converged,outer=m$outer.info$conv)
 }
 cb<-crossbasis(dd$avg_temp,lag=8,argvar=list(fun='lin'),arglag=list(fun='integer'))
 m<-gam(cases~period*cb+sin52+cos52+sin26+cos26+s(time_idx,k=30)+humidity_lag7+pm10_lag8+precipitation_lag7,data=dd,family=nb(),method='REML')
 ids<-match(paste0('periodPost:cbv1.l',1:5),names(coef(m)));stopifnot(!anyNA(ids));w<-rep(0,length(coef(m)));w[ids]<-1;b<-sum(w*coef(m));se<-sqrt(drop(t(w)%*%vcov(m)%*%w));contrast[[sn]]<-data.frame(scenario=sn,ratio=exp(b),lo=exp(b-1.96*se),hi=exp(b+1.96*se),p=2*pnorm(-abs(b/se)))
 for(t in c(24,25,26,26.4,27,28)){
  r<-rle(dd$avg_temp>t);dd$hw<-as.integer(rep(r$values&r$lengths>=2,r$lengths))
  m<-gam(cases~hw+sin52+cos52+sin26+cos26+s(time_idx,k=30)+humidity_lag7+pm10_lag8+precipitation_lag7+period,data=dd,family=nb(),method='REML');s<-summary(m)$p.table['hw',]
  heat[[length(heat)+1]]<-data.frame(scenario=sn,threshold=t,IRR=exp(s[1]),lo=exp(s[1]-1.96*s[2]),hi=exp(s[1]+1.96*s[2]),p=s[4]);fits[[length(fits)+1]]<-data.frame(scenario=sn,model=paste0('heat_',t),converged=m$converged,outer=m$outer.info$conv)
 }
}
for(n in c('results','fits','season','contrast'))write.csv(do.call(rbind,get(n)),file.path(out,paste0('professor_',n,'.csv')),row.names=FALSE)
h<-do.call(rbind,heat);h$p_holm<-ave(h$p,h$scenario,FUN=function(x)p.adjust(x,'holm'));write.csv(h,file.path(out,'professor_heat.csv'),row.names=FALSE)
print(do.call(rbind,replacement));print(do.call(rbind,contrast));cat('COMPLETE\n')
