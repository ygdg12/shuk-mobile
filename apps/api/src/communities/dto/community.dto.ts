import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsEnum,
  IsOptional,
  IsString,
  Length,
  MaxLength,
  ValidateNested,
} from 'class-validator';
import { Type } from 'class-transformer';
import { CommunityVisibility, PostType } from '@shuk/shared';

export class CommunityRuleDto {
  @ApiProperty()
  @IsString()
  @MaxLength(200)
  title!: string;

  @ApiProperty()
  @IsString()
  @MaxLength(5000)
  body!: string;
}

export class CreateCommunityDto {
  @ApiProperty()
  @IsString()
  @Length(3, 80)
  name!: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  description?: string;

  @ApiPropertyOptional({ enum: CommunityVisibility })
  @IsOptional()
  @IsEnum(CommunityVisibility)
  visibility?: CommunityVisibility;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  nsfw?: boolean;

  @ApiPropertyOptional({ type: [CommunityRuleDto] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(20)
  @ValidateNested({ each: true })
  @Type(() => CommunityRuleDto)
  rules?: CommunityRuleDto[];
}

export class UpdateCommunityRulesDto {
  @ApiProperty({ type: [CommunityRuleDto] })
  @IsArray()
  @ArrayMaxSize(20)
  @ValidateNested({ each: true })
  @Type(() => CommunityRuleDto)
  rules!: CommunityRuleDto[];
}

export class UpdateCommunitySettingsDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  description?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  postApprovalRequired?: boolean;

  @ApiPropertyOptional({ enum: PostType, isArray: true })
  @IsOptional()
  @IsArray()
  @IsEnum(PostType, { each: true })
  allowedPostTypes?: PostType[];
}
