#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/ioctl.h>
#include <drm/drm.h>
int main(void){int fd=open("/dev/dri/card0",O_RDWR);if(fd<0){perror("card0");return 1;}
 struct drm_mode_card_res r={0};ioctl(fd,DRM_IOCTL_MODE_GETRESOURCES,&r);uint32_t cn[8]={0};struct drm_mode_card_res q={0};q.connector_id_ptr=(uintptr_t)cn;q.count_connectors=r.count_connectors<8?r.count_connectors:8;ioctl(fd,DRM_IOCTL_MODE_GETRESOURCES,&q);
 for(unsigned c=0;c<q.count_connectors;c++){uint32_t p[64];uint64_t v[64];struct drm_mode_obj_get_properties g={.props_ptr=(uintptr_t)p,.prop_values_ptr=(uintptr_t)v,.count_props=64,.obj_id=cn[c],.obj_type=DRM_MODE_OBJECT_CONNECTOR};
  if(ioctl(fd,DRM_IOCTL_MODE_OBJ_GETPROPERTIES,&g))continue;
  for(unsigned i=0;i<g.count_props&&i<64;i++){struct drm_mode_get_property x={.prop_id=p[i]};ioctl(fd,DRM_IOCTL_MODE_GETPROPERTY,&x);if(strcmp(x.name,"DPMS"))continue;
   int s[2]={3,0};for(int k=0;k<2;k++){struct drm_mode_connector_set_property t={.value=s[k],.prop_id=p[i],.connector_id=cn[c]};int e=ioctl(fd,DRM_IOCTL_MODE_SETPROPERTY,&t);printf("conector %u dpms %d -> %d\n",cn[c],s[k],e);if(e)perror("dpms");sleep(2);}}}
 return 0;}
