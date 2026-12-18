suppressPackageStartupMessages({library(mgcv);library(dlnm)})
set.seed(260923)
args<-commandArgs(FALSE);root<-normalizePath(file.path(dirname(sub('^--file=','',args[grepl('^--file=',args)])),'..'));out<-file.path(root,'results');dir.create(out,showWarnings=FALSE)
d<-readRDS(file.path(root,'../제출버전_재현/results/baseline_panel.rds'));d$cases<-d$raw_cases
stopifnot(nrow(d)==1037,sum(d$cases)==27458,all(diff(d$year*52+d$week)==1))
d$calendar<-d$year*52+d$week;d$time_idx<-d$calendar-min(d$calendar)+1
cb<-crossbasis(d$avg_temp,lag=8,argvar=list(fun='lin'),arglag=list(fun='integer'))
# Conditional penalized sandwich: smoothing and NB theta treated as estimated fixed.
# Use original calendar gaps in the Bartlett HAC meat, not compressed retained row order.
hac<-function(m,dd,L){X<-model.matrix(m);idx<-as.integer(rownames(model.frame(m))); z<-dd[idx,];mu<-fitted(m);theta<-m$family$getTheta(TRUE);U<-X*as.numeric((z$cases-mu)/(1+mu/theta));tt<-z$calendar;M<-crossprod(U)
for(l in seq_len(L)){j<-match(tt-l,tt);ok<-!is.na(j);G<-crossprod(U[ok,,drop=FALSE],U[j[ok],,drop=FALSE]);M<-M+(1-l/(L+1))*(G+t(G))}; B<-m$Vp;V<-B%*%M%*%B; (V+t(V))/2}
contrast<-function(m,w,V){b<-sum(w*coef(m));se<-sqrt(max(0,drop(t(w)%*%V%*%w)));data.frame(ratio=exp(b),lo=exp(b-1.96*se),hi=exp(b+1.96*se),p=2*pnorm(-abs(b/se)),log_estimate=b,se=se)}
rows<-list();diagnostics<-list();fits<-list()
fitrun<-function(dd,label,k=30,phase=FALSE,lag=7){rownames(dd)<-seq_len(nrow(dd));dd$rain<-dd[[paste0('precipitation_lag',lag)]];dd$hum<-dd[[paste0('humidity_lag',lag)]];dd$pm<-dd[[paste0('pm10_lag',if(lag==7)8 else lag)]]
periodterm<-if(phase)'phase' else 'period';f<-as.formula(paste0('cases~',periodterm,'*cb+sin52+cos52+sin26+cos26+s(time_idx,k=',k,',bs="tp")+hum+pm+rain'));m<-gam(f,data=dd,family=nb(),method='REML',na.action=na.omit)
cn<-names(coef(m));weights<-list();if(!phase){w<-rep(0,length(cn));w[match(paste0('periodPost:cbv1.l',1:5),cn)]<-1;weights[['Post versus Pre']]<-w}else{for(lev in levels(dd$phase)[-1]){w<-rep(0,length(cn));w[match(paste0('phase',lev,':cbv1.l',1:5),cn)]<-1;weights[[paste(lev,'versus Pre')]]<-w}; weights[['Late versus During']]<-weights[[2]]-weights[[1]]}
for(nm in names(weights))for(L in c(0,12,26)){V<-if(L==0)vcov(m)else hac(m,dd,L);rows[[length(rows)+1]]<<-cbind(data.frame(scenario=label,contrast=nm,k=k,n=nobs(m),covariance=if(L==0)'model'else paste0('HAC',L)),contrast(m,weights[[nm]],V))}
r<-residuals(m,type='pearson');diagnostics[[length(diagnostics)+1]]<<-data.frame(scenario=label,n=nobs(m),converged=m$converged,theta=m$family$getTheta(TRUE),AIC=AIC(m),zero_observed=mean(m$y==0),zero_predicted=mean(dnbinom(0,mu=fitted(m),size=m$family$getTheta(TRUE))),acf1=acf(r,plot=FALSE)$acf[2],LB12=Box.test(r,lag=12,type='Ljung-Box')$p.value,LB26=Box.test(r,lag=26,type='Ljung-Box')$p.value)
if(label=='submitted_specification'){saveRDS(m,file.path(out,'primary_dl_model.rds'));write.csv(k.check(m),file.path(out,'primary_basis_check.csv'));write.csv(data.frame(lag=0:52,acf=as.numeric(acf(r,plot=FALSE,lag.max=52)$acf)),file.path(out,'primary_residual_acf.csv'),row.names=FALSE)}
cat(label,'complete\n');flush.console(); invisible(m)}
fitrun(d,'submitted_specification')
for(k in c(15,45,60))fitrun(d,paste0('trend_k',k),k=k)
for(l in c(0,1,2,3,4,8))fitrun(d,paste0('coexposure_lag',l),lag=l)
dd<-d;dd$precipitation_lag7<-dd$precipitation_condobs_lag7;fitrun(dd,'rain_observed_only_common_weeks')
for(y in c(2020,2021)){dd<-d;dd$cases[dd$year>=2020&dd$year<=y]<-NA;fitrun(dd,paste0('washout_2020_to_',y))}
dd<-d;dd$cases[dd$year==2006&dd$week==25|dd$year==2024&dd$week==27]<-NA;fitrun(dd,'omit_two_peak_weeks')
for(cut in c(2022*52+1,2023*52+19)){dd<-d;dd$phase<-factor(ifelse(dd$period=='Pre','Pre',ifelse(dd$calendar<cut,'During','Late')),levels=c('Pre','During','Late'));fitrun(dd,paste0('three_period_late_',if(cut==2022*52+1)'2022W01'else'2023W19'),phase=TRUE)}
write.csv(do.call(rbind,rows),file.path(out,'direct_contrasts.csv'),row.names=FALSE);write.csv(do.call(rbind,diagnostics),file.path(out,'model_diagnostics.csv'),row.names=FALSE)
hrows<-list();for(t in c(24,25,26,26.4,27,28)){dd<-d;rownames(dd)<-seq_len(nrow(dd));r<-rle(dd$avg_temp>t);dd$hw<-as.integer(rep(r$values&r$lengths>=2,r$lengths));episodes<-sum(r$values&r$lengths>=2)
for(kind in c('minimal','adjusted')){f<-if(kind=='minimal')cases~hw+sin52+cos52+sin26+cos26+time_idx else cases~hw+sin52+cos52+sin26+cos26+s(time_idx,k=30)+humidity_lag7+pm10_lag8+precipitation_lag7+period;m<-gam(f,data=dd,family=nb(),method=if(kind=='minimal')'ML'else'REML');w<-rep(0,length(coef(m)));w[match('hw',names(coef(m)))]<-1
for(L in c(0,12,26)){hrows[[length(hrows)+1]]<-cbind(data.frame(threshold=t,model=kind,covariance=if(L==0)'model'else paste0('HAC',L),event_weeks=sum(dd$hw),episodes=episodes),contrast(m,w,if(L==0)vcov(m)else hac(m,dd,L)))}}}
h<-do.call(rbind,hrows);h$p_holm<-ave(h$p,interaction(h$model,h$covariance),FUN=function(x)p.adjust(x,'holm'));write.csv(h,file.path(out,'heat_hac.csv'),row.names=FALSE)
# Annual circular permutation, zero totals excluded explicitly; identical algorithm across scenarios.
set.seed(260923);aout<-list();pout<-list();donors<-list();sc<-list(observed=d,omit_peaks=d)
sc$omit_peaks$cases[sc$omit_peaks$year==2006&sc$omit_peaks$week==25|sc$omit_peaks$year==2024&sc$omit_peaks$week==27]<-NA
for(width in c(0,1)){dd<-d;for(i in which(d$year==2006&d$week==25|d$year==2024&d$week==27)){ix<-d$year!=d$year[i]&d$period==d$period[i]&abs(d$week-d$week[i])<=width;dd$cases[i]<-floor(mean(d$cases[ix])+0.5);donors[[length(donors)+1]]<-data.frame(width=width,year=d$year[i],week=d$week[i],observed=d$cases[i],donor_years=length(unique(d$year[ix])),donor_weeks=sum(ix),reference_mean=mean(d$cases[ix]),hypothetical_integer=dd$cases[i])};sc[[paste0('hypothetical_width',width)]]<-dd}
for(nm in names(sc)){x<-sc[[nm]];x<-x[x$year!=2020&!is.na(x$cases),];a<-do.call(rbind,lapply(split(x,x$year),function(y){total<-sum(y$cases);v<-sum(y$cases*exp(1i*2*pi*(y$week-1)/52));data.frame(scenario=nm,year=y$year[1],period=as.character(y$period[1]),total=total,angle=if(total>0)Arg(v)else NA_real_)}));aout[[nm]]<-a;a<-a[!is.na(a$angle),];g<-a$period=='Post';meanang<-function(z)Arg(mean(exp(1i*z)));signed<-function(g)Arg(exp(1i*(meanang(a$angle[g])-meanang(a$angle[!g]))));obs<-abs(signed(g));sims<-replicate(9999,abs(signed(sample(g))));pout[[nm]]<-data.frame(scenario=nm,pre_years=sum(!g),post_years=sum(g),shift_weeks=signed(g)*52/(2*pi),p=(1+sum(sims>=obs))/10000)}
write.csv(do.call(rbind,aout),file.path(out,'annual_centres.csv'),row.names=FALSE);write.csv(do.call(rbind,pout),file.path(out,'annual_permutation.csv'),row.names=FALSE);write.csv(do.call(rbind,donors),file.path(out,'donor_values.csv'),row.names=FALSE)
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'));cat('COMPLETE\n')
