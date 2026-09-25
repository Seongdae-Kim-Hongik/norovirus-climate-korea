suppressPackageStartupMessages({library(mgcv);library(dlnm)})
# Data-definition sensitivity: the principal quantities under the earlier regional case aggregation
# (26,621 cases, 765 fewer than the national subtotals) and under the earlier precipitation definition
# (mean of non-blank station-days). The primary panel uses national counts with week 53 folded and
# precipitation with blank days coded as 0.
root<-normalizePath(file.path(dirname(gsub('~\\+~',' ',sub('^--file=', '', grep('^--file=', commandArgs(FALSE), value=TRUE)[1]))), '..'));out<-file.path(root,'results');d<-readRDS(file.path(out,'baseline_panel.rds'))
set.seed(260923)
cb<-crossbasis(d$avg_temp,lag=c(0,8),argvar=list(fun='lin'),arglag=list(fun='integer'))
rad<-function(w)2*pi*(w-1)/52;cm<-function(w,y)atan2(sum(y*sin(rad(w))),sum(y*cos(rad(w))))%%(2*pi)
distang<-function(a,b)abs(atan2(sin(a-b),cos(a-b)));meanang<-function(z)atan2(mean(sin(z)),mean(cos(z)))
run<-function(label,cases,ptag){
 dd<-d;dd$cases<-cases;dd$precip7<-dd[[paste0(ptag,'_lag7')]];dd$precip3<-dd[[paste0(ptag,'_lag3')]]
 # direct period contrast, cumulative lags 0-4, unified spline-trend model
 m<-gam(cases~period*cb+sin52+cos52+sin26+cos26+s(time_idx,k=30)+humidity_lag7+pm10_lag8+precip7,data=dd,family=nb(),method='REML')
 ids<-match(paste0('periodPost:cbv1.l',1:5),names(coef(m)));stopifnot(!anyNA(ids));w<-numeric(length(coef(m)));w[ids]<-1;b<-sum(w*coef(m));se<-sqrt(drop(t(w)%*%vcov(m)%*%w))
 # period-specific temperature smooth vs common smooth (ML, period main effect in both)
 f0<-cases~period+s(time_idx,k=30)+sin52+cos52+sin26+cos26+s(avg_temp_lag3,k=6)+s(humidity_lag7,k=6)+s(pm10_lag8,k=6)+s(precip7,k=6)
 f1<-cases~period+s(time_idx,k=30)+sin52+cos52+sin26+cos26+s(avg_temp_lag3,by=period,k=6)+s(humidity_lag7,k=6)+s(pm10_lag8,k=6)+s(precip7,k=6)
 m0<-gam(f0,data=dd,family=nb(),method='ML');m1<-gam(f1,data=dd,family=nb(),method='ML');a<-anova(m0,m1,test='Chisq')
 # year-level permutation test of the circular centre of mass (2020 excluded)
 x<-dd[dd$year!=2020,];ay<-do.call(rbind,lapply(split(x,x$year),function(y)data.frame(period=as.character(y$period[1]),angle=cm(y$week,y$cases))))
  set.seed(260923)   # identical permutation draws for every definition
 g<-ay$period=='Post';stat<-function(g)distang(meanang(ay$angle[g]),meanang(ay$angle[!g]));obs<-stat(g);perms<-replicate(9999,stat(sample(g)))
 shift<-atan2(sin(meanang(ay$angle[g])-meanang(ay$angle[!g])),cos(meanang(ay$angle[g])-meanang(ay$angle[!g])))*52/(2*pi)
 # descriptive peaks
 pk<-sapply(c('Pre','Post'),function(per){a2<-aggregate(cases~week,dd[dd$period==per,],mean);a2$week[which.max(a2$cases)]})
 # six thresholds, fully adjusted, Holm
 hw<-do.call(rbind,lapply(c(24,25,26,26.4,27,28),function(t){r<-rle(dd$avg_temp>t);dd$hw<-as.integer(rep(r$values&r$lengths>=2,r$lengths))
  mh<-gam(cases~hw+sin52+cos52+sin26+cos26+s(time_idx,k=30)+humidity_lag7+pm10_lag8+precip7+period,data=dd,family=nb(),method='REML');s<-summary(mh)$p.table['hw',]
  data.frame(threshold=t,IRR=exp(s[1]),lo=exp(s[1]-1.96*s[2]),hi=exp(s[1]+1.96*s[2]),p=s[4])}));hw$p_holm<-p.adjust(hw$p,'holm')
 list(main=data.frame(definition=label,total=sum(dd$cases),contrast=exp(b),lo=exp(b-1.96*se),hi=exp(b+1.96*se),p=2*pnorm(-abs(b/se)),temp_delta_AIC=AIC(m1)-AIC(m0),temp_p_approx=a[2,ncol(a)],perm_shift_weeks=shift,perm_p=(1+sum(perms>=obs))/10000,peak_pre=pk[1],peak_post=pk[2],min_holm_p=min(hw$p_holm)),
      heat=cbind(definition=label,hw))
}
res<-list(run('primary',d$cases,'precipitation'),run('regional_counts',d$cases_regional,'precipitation'),run('precipitation_conditional',d$cases,'precipitation_condobs'),run('regional_counts+precipitation_conditional',d$cases_regional,'precipitation_condobs'))
main<-do.call(rbind,lapply(res,`[[`,'main'));heat<-do.call(rbind,lapply(res,`[[`,'heat'))
write.csv(main,file.path(out,'definition_sensitivity.csv'),row.names=FALSE);write.csv(heat,file.path(out,'definition_sensitivity_heat.csv'),row.names=FALSE)
print(main);print(heat);cat('COMPLETE\n')
